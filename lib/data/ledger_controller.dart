import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/config.dart';
import '../core/utils/dates.dart';
import 'household_roster.dart';
import 'models/models.dart';
import 'seed.dart';
import 'settlement_math.dart';

/// Single source of truth for the household ledger.
///
/// Demo mode stores everything in SharedPreferences. Supabase mode reads and
/// writes the remote tables, keeps a local cache for offline viewing, and
/// queues writes until the device is online again.
class LedgerController extends ChangeNotifier {
  LedgerController();

  static const _cacheKey = 'hearth.cache.v1';
  static const _sessionKey = 'hearth.demo.session';
  static const _queueKey = 'hearth.write.queue';
  static const _currencyKey = 'hearth.currency';
  static const _syncEvery = Duration(seconds: 12);

  final _uuid = const Uuid();

  bool ready = false;
  bool loading = false;
  bool online = true;
  String? error;

  Profile? currentUser;
  List<Profile> members = [];
  Map<String, String> _memberAliases = {};
  List<Category> categories = [];
  List<Expense> expenses = [];
  List<RecurringTemplate> templates = [];
  List<Settlement> settlements = [];
  String currency = AppConfig.defaultCurrency;

  RealtimeChannel? _channel;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  Timer? _syncTimer;
  bool _flushing = false;

  String get modeLabel => AppConfig.useSupabase ? 'Private cloud' : 'Demo on this device';

  Future<void> bootstrap() async {
    loading = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    currency = prefs.getString(_currencyKey) ?? AppConfig.defaultCurrency;
    await _restoreCache(prefs);

    if (AppConfig.useSupabase) {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        await flushQueue();
        if (currentUser == null) {
          await _loadRemote();
        }
        if (currentUser != null) {
          _subscribe();
          _startSyncLoop();
        }
      }
    } else {
      final saved = prefs.getString(_sessionKey);
      if (saved != null) {
        currentUser = members.cast<Profile?>().firstWhere(
              (m) => m?.id == saved,
              orElse: () => null,
            );
      }
      if (expenses.isEmpty && categories.isEmpty) {
        _loadDemoSeed();
      }
    }

    loading = false;
    ready = true;
    notifyListeners();
    unawaited(_watchConnectivity());
  }

  Future<void> _watchConnectivity() async {
    try {
      _connectivity = Connectivity().onConnectivityChanged.listen((results) async {
        final nowOnline = results.any((r) => r != ConnectivityResult.none);
        if (nowOnline != online) {
          online = nowOnline;
          notifyListeners();
        }
        if (nowOnline) await syncNow();
      });
      final current = await Connectivity().checkConnectivity();
      online = current.any((r) => r != ConnectivityResult.none) || !AppConfig.useSupabase;
      notifyListeners();
    } catch (_) {
      online = true;
    }
  }

  void _loadDemoSeed() {
    members = List.of(DemoHousehold.members);
    _memberAliases = {for (final member in members) member.id: member.id};
    categories = DemoHousehold.categories();
    expenses = DemoHousehold.sampleExpenses(DateTime.now());
    templates = DemoHousehold.sampleTemplates();
    settlements = [];
  }

  Future<bool> signIn(String name, String password) async {
    error = null;
    final account = HouseholdAccounts.byName(name);
    if (account == null) {
      error = 'Choose Keval, Devansh, or Dhruvi.';
      notifyListeners();
      return false;
    }
    if (AppConfig.householdPin.isEmpty || password.trim() != AppConfig.householdPin) {
      error = 'That password is not correct.';
      notifyListeners();
      return false;
    }
    if (!AppConfig.useSupabase) {
      final member = DemoHousehold.byName(account.name);
      if (member == null) {
        error = 'That person is not in this household.';
        notifyListeners();
        return false;
      }
      currentUser = member;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, currentUser!.id);
      await _persistCache();
      notifyListeners();
      return true;
    }
    try {
      await _signInWithPassword(account.email);
      await _loadRemote();
      if (currentUser == null) {
        await Supabase.instance.client.auth.signOut();
        error =
            'This household is not set up yet. Run supabase/household_login.sql in the Supabase SQL editor, then sign in again.';
        notifyListeners();
        return false;
      }
      _subscribe();
      _startSyncLoop();
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      error = _authMessage(e.message);
    } catch (_) {
      error = 'Could not sign in. Check the connection and try again.';
    }
    notifyListeners();
    return false;
  }

  Future<void> _signInWithPassword(String email) async {
    final auth = Supabase.instance.client.auth;
    try {
      await auth.signInWithPassword(
        email: email,
        password: AppConfig.supabasePassword,
      );
      return;
    } on AuthException catch (e) {
      final text = e.message.toLowerCase();
      final canCreate = text.contains('invalid login') ||
          text.contains('invalid credentials') ||
          text.contains('email not confirmed');
      if (!canCreate) rethrow;
    }

    try {
      final created = await auth.signUp(
        email: email,
        password: AppConfig.supabasePassword,
      );
      if (created.session != null) return;
    } on AuthException catch (e) {
      final text = e.message.toLowerCase();
      if (!(text.contains('already registered') || text.contains('already been registered'))) {
        rethrow;
      }
    }

    try {
      await auth.signInWithPassword(
        email: email,
        password: AppConfig.supabasePassword,
      );
    } on AuthException {
      throw const AuthException(
        'Could not sign in. Run supabase/household_login.sql in the Supabase SQL editor, then try again.',
      );
    }
  }

  Future<void> signOut() async {
    _stopSyncLoop();
    if (AppConfig.useSupabase) {
      await _channel?.unsubscribe();
      await Supabase.instance.client.auth.signOut();
    }
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    notifyListeners();
  }

  Future<void> refresh() async {
    await syncNow();
    notifyListeners();
  }

  Future<void> syncNow() async {
    if (!AppConfig.useSupabase || currentUser == null) return;
    if (!online) return;
    await flushQueue();
  }

  Future<void> setCurrency(String code) async {
    currency = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currencyKey, code);
    await _runWrite('currency', {'currency': code}, () async {
      if (AppConfig.useSupabase && currentUser != null) {
        await Supabase.instance.client
            .from('groups')
            .update({'currency': code})
            .eq('id', AppConfig.householdGroupId);
      }
    });
  }

  Future<void> renameSelf(String name) async {
    final user = currentUser;
    if (user == null) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    currentUser = user.copyWith(displayName: trimmed);
    members = [
      for (final m in members) m.id == user.id ? currentUser! : m,
    ];
    await _runWrite('rename', {'name': trimmed}, () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client
            .from('profiles')
            .update({'display_name': trimmed}).eq('id', user.id);
      }
    });
  }

  Future<void> addCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final category = Category(
      id: _uuid.v4(),
      groupId: AppConfig.householdGroupId,
      name: trimmed,
      icon: 'more_horiz',
      color: '#C86B4E',
      isSystem: false,
    );
    categories = [...categories, category];
    await _runWrite('category', category.toJson(), () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client.from('categories').insert({
          'id': category.id,
          'group_id': category.groupId,
          'name': category.name,
          'icon': category.icon,
          'color': category.color,
          'is_system': false,
          'created_by': currentUser?.id,
        });
      }
    });
  }

  Future<void> saveExpense({
    String? id,
    required double amount,
    required String categoryId,
    String? subcategory,
    required String description,
    required DateTime date,
    required ExpenseType type,
    required String paidBy,
    String? paymentMethod,
    String? receiptPath,
    required SplitType splitType,
    List<ExpenseSplit> splits = const [],
    bool alsoRecurring = false,
    int dayOfMonth = 1,
  }) async {
    final user = currentUser;
    if (user == null) return;
    final existing = id == null
        ? null
        : expenses.cast<Expense?>().firstWhere((e) => e?.id == id, orElse: () => null);
    final expense = Expense(
      id: id ?? _uuid.v4(),
      groupId: AppConfig.householdGroupId,
      amount: amount,
      currency: currency,
      categoryId: categoryId,
      subcategory: subcategory,
      description: description.trim(),
      expenseDate: dateOnly(date),
      type: type,
      addedBy: existing?.addedBy ?? user.id,
      paidBy: paidBy,
      paymentMethod: paymentMethod,
      receiptPath: receiptPath,
      splitType: splitType,
      recurringTemplateId: existing?.recurringTemplateId,
      createdAt: existing?.createdAt ?? DateTime.now(),
      splits: splits,
    );
    if (existing == null) {
      expenses = [...expenses, expense];
    } else {
      expenses = [for (final e in expenses) e.id == expense.id ? expense : e];
    }

    String? templateId;
    if (alsoRecurring || type == ExpenseType.recurring) {
      templateId = expense.recurringTemplateId ?? _uuid.v4();
      final template = RecurringTemplate(
        id: templateId,
        groupId: expense.groupId,
        amount: amount,
        currency: currency,
        categoryId: categoryId,
        subcategory: subcategory,
        description: description.trim(),
        paidBy: paidBy,
        paymentMethod: paymentMethod,
        splitType: splitType,
        dayOfMonth: dayOfMonth.clamp(1, 28),
        isActive: true,
        createdBy: user.id,
      );
      final exists = templates.any((t) => t.id == template.id);
      templates = exists
          ? [for (final t in templates) t.id == template.id ? template : t]
          : [...templates, template];
    }

    final saved = Expense(
      id: expense.id,
      groupId: expense.groupId,
      amount: expense.amount,
      currency: expense.currency,
      categoryId: expense.categoryId,
      subcategory: expense.subcategory,
      description: expense.description,
      expenseDate: expense.expenseDate,
      type: expense.type,
      addedBy: expense.addedBy,
      paidBy: expense.paidBy,
      paymentMethod: expense.paymentMethod,
      receiptPath: expense.receiptPath,
      splitType: expense.splitType,
      recurringTemplateId: templateId ?? expense.recurringTemplateId,
      createdAt: expense.createdAt,
      splits: expense.splits,
    );
    expenses = [for (final e in expenses) e.id == saved.id ? saved : e];

    await _runWrite('expense', saved.toJson(), () async {
      if (!AppConfig.useSupabase) return;
      await Supabase.instance.client.from('expenses').upsert(_expenseRow(saved));
      await Supabase.instance.client
          .from('expense_splits')
          .delete()
          .eq('expense_id', expense.id);
      if (splitType == SplitType.custom && splits.isNotEmpty) {
        await Supabase.instance.client.from('expense_splits').insert([
          for (final s in splits)
            {'expense_id': expense.id, 'user_id': s.userId, 'amount': s.amount},
        ]);
      }
      if (templateId != null) {
        final template = templates.firstWhere((t) => t.id == templateId);
        await Supabase.instance.client.from('recurring_templates').upsert(template.toJson());
      }
    });
  }

  Future<void> deleteExpense(String id) async {
    expenses = expenses.where((e) => e.id != id).toList();
    await _runWrite('delete-expense', {'id': id}, () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client.from('expenses').delete().eq('id', id);
      }
    });
  }

  Future<void> toggleTemplate(String id, bool active) async {
    templates = [
      for (final t in templates) t.id == id ? t.copyWith(isActive: active) : t,
    ];
    await _runWrite('template-toggle', {'id': id, 'active': active}, () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client
            .from('recurring_templates')
            .update({'is_active': active}).eq('id', id);
      }
    });
  }

  /// Creates this month's expense for every active bill that is not already posted.
  Future<int> generateRecurring([DateTime? month]) async {
    final user = currentUser;
    if (user == null) return 0;
    final now = month ?? DateTime.now();
    final key = monthKey(now);
    var created = 0;
    final additions = <Expense>[];
    for (final template in templates.where((t) => t.isActive)) {
      final already = expenses.any((e) =>
          e.recurringTemplateId == template.id && monthKey(e.expenseDate) == key);
      if (already) continue;
      final day = template.dayOfMonth.clamp(1, 28);
      additions.add(Expense(
        id: _uuid.v4(),
        groupId: template.groupId,
        amount: template.amount,
        currency: template.currency,
        categoryId: template.categoryId,
        subcategory: template.subcategory,
        description: template.description,
        expenseDate: DateTime(now.year, now.month, day),
        type: ExpenseType.recurring,
        addedBy: user.id,
        paidBy: template.paidBy,
        paymentMethod: template.paymentMethod,
        splitType: template.splitType,
        recurringTemplateId: template.id,
        createdAt: DateTime.now(),
      ));
      created++;
    }
    if (additions.isEmpty) {
      notifyListeners();
      return 0;
    }
    expenses = [...expenses, ...additions];
    await _runWrite(
      'generate',
      {'expenses': additions.map((e) => e.toJson()).toList()},
      () async {
        if (!AppConfig.useSupabase) return;
        await Supabase.instance.client.from('expenses').insert([
          for (final e in additions) _expenseRow(e),
        ]);
      },
    );
    return created;
  }

  Future<void> recordSettlement({
    required String fromUser,
    required String toUser,
    required double amount,
    String? note,
  }) async {
    final user = currentUser;
    if (user == null) return;
    final settlement = Settlement(
      id: _uuid.v4(),
      groupId: AppConfig.householdGroupId,
      fromUser: fromUser,
      toUser: toUser,
      amount: amount,
      note: note,
      settledAt: DateTime.now(),
      createdBy: user.id,
    );
    settlements = [...settlements, settlement];
    await _runWrite('settlement', settlement.toJson(), () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client.from('settlements').insert(settlement.toJson());
      }
    });
  }

  Future<void> deleteSettlement(String id) async {
    settlements = settlements.where((s) => s.id != id).toList();
    await _runWrite('delete-settlement', {'id': id}, () async {
      if (AppConfig.useSupabase) {
        await Supabase.instance.client.from('settlements').delete().eq('id', id);
      }
    });
  }

  List<Expense> expensesIn(DatePeriod period) =>
      expenses.where((e) => period.contains(e.expenseDate)).toList();

  Map<String, double> paidByIn(DatePeriod period) {
    final map = {for (final m in members) m.id: 0.0};
    for (final e in expensesIn(period)) {
      map[e.paidBy] = (map[e.paidBy] ?? 0) + e.amount;
    }
    return map;
  }

  Map<String, double> categoryTotals(DatePeriod period) {
    final map = <String, double>{};
    for (final e in expensesIn(period)) {
      map[e.categoryId] = (map[e.categoryId] ?? 0) + e.amount;
    }
    return map;
  }

  List<SettleSuggestion> suggestionsFor(DatePeriod period) {
    final net = SettlementMath.netBalances(
      members: members,
      expenses: expensesIn(period),
      settlements: settlements.where((s) => period.contains(s.settledAt)).toList(),
    );
    return SettlementMath.simplify(net);
  }

  Map<String, double> netsFor(DatePeriod period) => SettlementMath.netBalances(
        members: members,
        expenses: expensesIn(period),
        settlements: settlements.where((s) => period.contains(s.settledAt)).toList(),
      );

  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Profile? memberById(String id) {
    final canonical = HouseholdRoster.canonicalId(_memberAliases, id);
    for (final m in members) {
      if (m.id == canonical || m.id == id) return m;
    }
    return null;
  }

  Expense _remapExpense(Expense expense) {
    return expense.copyWith(
      addedBy: HouseholdRoster.canonicalId(_memberAliases, expense.addedBy),
      paidBy: HouseholdRoster.canonicalId(_memberAliases, expense.paidBy),
      splits: [
        for (final split in expense.splits)
          ExpenseSplit(
            userId: HouseholdRoster.canonicalId(_memberAliases, split.userId),
            amount: split.amount,
          ),
      ],
    );
  }

  List<Category> get rootCategories =>
      categories.where((c) => c.parentId == null).toList();

  List<Category> childrenOf(String parentId) =>
      categories.where((c) => c.parentId == parentId).toList();

  String exportCsv(DatePeriod period) {
    final buffer = StringBuffer(
      'date,amount,currency,category,subcategory,description,type,paid_by,added_by,payment_method\n',
    );
    final rows = expensesIn(period)
      ..sort((a, b) => a.expenseDate.compareTo(b.expenseDate));
    for (final e in rows) {
      buffer.writeln([
        e.expenseDate.toIso8601String().split('T').first,
        e.amount.toStringAsFixed(2),
        e.currency,
        _csv(categoryById(e.categoryId)?.name ?? ''),
        _csv(e.subcategory ?? ''),
        _csv(e.description),
        e.type.db,
        _csv(memberById(e.paidBy)?.displayName ?? ''),
        _csv(memberById(e.addedBy)?.displayName ?? ''),
        _csv(e.paymentMethod ?? ''),
      ].join(','));
    }
    return buffer.toString();
  }

  String _csv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  String _authMessage(String raw) {
    final text = raw.toLowerCase();
    if (text.contains('not invited') ||
        text.contains('database error saving new user') ||
        text.contains('unexpected_failure')) {
      return 'This household is not set up yet. Run supabase/household_login.sql in the Supabase SQL editor, then sign in again.';
    }
    if (text.contains('email not confirmed')) {
      return 'Run supabase/household_login.sql in the Supabase SQL editor, then sign in again.';
    }
    if (text.contains('invalid login') || text.contains('invalid credentials')) {
      return 'Could not sign in. Run supabase/household_login.sql once, then try again.';
    }
    return raw;
  }

  Future<void> _runWrite(
    String kind,
    Map<String, dynamic> payload,
    Future<void> Function() remote,
  ) async {
    notifyListeners();
    await _persistCache();
    if (!AppConfig.useSupabase) return;
    if (!online) {
      await _enqueue(kind, payload);
      return;
    }
    try {
      await remote();
    } catch (e) {
      error = 'Saved on this device. Sync failed: $e';
      await _enqueue(kind, payload);
      notifyListeners();
    }
  }

  Future<void> flushQueue() async {
    if (!AppConfig.useSupabase || !online || _flushing) return;
    if (Supabase.instance.client.auth.currentUser == null) return;
    _flushing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_queueKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        final remaining = <dynamic>[];
        var failed = false;
        for (final item in list) {
          if (failed) {
            remaining.add(item);
            continue;
          }
          try {
            await _replay(Map<String, dynamic>.from(item as Map));
          } catch (e) {
            failed = true;
            remaining.add(item);
            error = 'Saved on this device. Sync failed: $e';
          }
        }
        if (remaining.isEmpty) {
          await prefs.remove(_queueKey);
        } else {
          await prefs.setString(_queueKey, jsonEncode(remaining));
        }
        if (failed) return;
      }
      await _loadRemote();
    } finally {
      _flushing = false;
    }
  }

  Future<void> _replay(Map<String, dynamic> item) async {
    final kind = item['kind'] as String? ?? '';
    final payload = Map<String, dynamic>.from(item['payload'] as Map? ?? {});
    final client = Supabase.instance.client;
    switch (kind) {
      case 'rename':
        final user = client.auth.currentUser;
        if (user == null) return;
        await client.from('profiles').update({'display_name': payload['name']}).eq('id', user.id);
      case 'category':
        await client.from('categories').upsert({
          'id': payload['id'],
          'group_id': payload['group_id'],
          'name': payload['name'],
          'icon': payload['icon'],
          'color': payload['color'],
          'is_system': false,
          'created_by': currentUser?.id ?? client.auth.currentUser?.id,
        });
      case 'expense':
        await _upsertExpense(payload);
      case 'delete-expense':
        await client.from('expenses').delete().eq('id', payload['id']);
      case 'template-toggle':
        await client
            .from('recurring_templates')
            .update({'is_active': payload['active']}).eq('id', payload['id']);
      case 'generate':
        final rows = (payload['expenses'] as List? ?? [])
            .map((e) => _expenseRow(Expense.fromJson(Map<String, dynamic>.from(e as Map))))
            .toList();
        if (rows.isNotEmpty) {
          await client.from('expenses').upsert(rows);
        }
      case 'settlement':
        await client.from('settlements').upsert(payload);
      case 'delete-settlement':
        await client.from('settlements').delete().eq('id', payload['id']);
      case 'currency':
        await client
            .from('groups')
            .update({'currency': payload['currency']})
            .eq('id', AppConfig.householdGroupId);
    }
  }

  Future<void> _upsertExpense(Map<String, dynamic> payload) async {
    final expense = Expense.fromJson(payload);
    final client = Supabase.instance.client;
    await client.from('expenses').upsert(_expenseRow(expense));
    await client.from('expense_splits').delete().eq('expense_id', expense.id);
    if (expense.splitType == SplitType.custom && expense.splits.isNotEmpty) {
      await client.from('expense_splits').insert([
        for (final s in expense.splits)
          {'expense_id': expense.id, 'user_id': s.userId, 'amount': s.amount},
      ]);
    }
    final templateId = expense.recurringTemplateId;
    if (templateId != null) {
      RecurringTemplate? template;
      for (final t in templates) {
        if (t.id == templateId) template = t;
      }
      if (template != null) {
        await client.from('recurring_templates').upsert(template.toJson());
      }
    }
  }

  Map<String, dynamic> _expenseRow(Expense expense) => {
        'id': expense.id,
        'group_id': expense.groupId,
        'amount': expense.amount,
        'currency': expense.currency,
        'category_id': expense.categoryId,
        'subcategory': expense.subcategory,
        'description': expense.description,
        'expense_date': expense.expenseDate.toIso8601String().split('T').first,
        'type': expense.type.db,
        'added_by': expense.addedBy,
        'paid_by': expense.paidBy,
        'payment_method': expense.paymentMethod,
        'receipt_path': expense.receiptPath,
        'split_type': expense.splitType.db,
        'recurring_template_id': expense.recurringTemplateId,
      };

  Future<void> _enqueue(String kind, Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_queueKey);
    final list = existing == null
        ? <dynamic>[]
        : jsonDecode(existing) as List<dynamic>;
    list.add({'kind': kind, 'payload': payload, 'at': DateTime.now().toIso8601String()});
    await prefs.setString(_queueKey, jsonEncode(list));
  }

  Future<void> _persistCache() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = {
      'members': members.map((m) => m.toJson()).toList(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'templates': templates.map((t) => t.toJson()).toList(),
      'settlements': settlements.map((s) => s.toJson()).toList(),
    };
    await prefs.setString(_cacheKey, jsonEncode(snapshot));
  }

  Future<void> _restoreCache(SharedPreferences prefs) async {
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final cachedMembers = (json['members'] as List)
          .map((e) => Profile.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      members = HouseholdRoster.visible(cachedMembers);
      _memberAliases = HouseholdRoster.aliases(cachedMembers, members);
      categories = (json['categories'] as List)
          .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      expenses = (json['expenses'] as List)
          .map((e) => _remapExpense(Expense.fromJson(Map<String, dynamic>.from(e))))
          .toList();
      templates = (json['templates'] as List)
          .map((e) => RecurringTemplate.fromJson(Map<String, dynamic>.from(e)))
          .map((t) => t.copyWith(paidBy: HouseholdRoster.canonicalId(_memberAliases, t.paidBy)))
          .toList();
      settlements = (json['settlements'] as List)
          .map((e) => Settlement.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      // A corrupt cache should not block sign-in.
    }
  }

  Future<void> _loadRemote() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final profileRows = await client.from('profiles').select();
    final loaded = (profileRows as List)
        .map((e) => Profile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    members = HouseholdRoster.visible(loaded, currentUserId: user.id);
    _memberAliases = HouseholdRoster.aliases(loaded, members);
    currentUser = loaded.cast<Profile?>().firstWhere(
          (m) => m?.id == user.id,
          orElse: () => null,
        );
    if (currentUser == null) {
      members = [];
      _memberAliases = {};
      return;
    }
    if (memberById(currentUser!.id) == null) {
      members = [...members, currentUser!];
    }
    final categoryRows = await client.from('categories').select();
    categories = (categoryRows as List)
        .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final expenseRows = await client
        .from('expenses')
        .select('*, expense_splits(*)')
        .order('expense_date', ascending: false);
    expenses = (expenseRows as List)
        .map((e) => _remapExpense(Expense.fromJson(Map<String, dynamic>.from(e))))
        .toList();
    final templateRows = await client.from('recurring_templates').select();
    templates = (templateRows as List)
        .map((e) => RecurringTemplate.fromJson(Map<String, dynamic>.from(e)))
        .map((t) => t.copyWith(paidBy: HouseholdRoster.canonicalId(_memberAliases, t.paidBy)))
        .toList();
    final settlementRows = await client.from('settlements').select();
    settlements = (settlementRows as List)
        .map((e) => Settlement.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final group = await client
        .from('groups')
        .select('currency')
        .eq('id', AppConfig.householdGroupId)
        .maybeSingle();
    if (group != null && group['currency'] != null) {
      currency = group['currency'] as String;
    }
    await _persistCache();
  }

  void _subscribe() {
    final client = Supabase.instance.client;
    _channel?.unsubscribe();
    var channel = client.channel('household');
    for (final table in const [
      'expenses',
      'expense_splits',
      'settlements',
      'categories',
      'recurring_templates',
      'profiles',
      'groups',
    ]) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => syncNow().then((_) => notifyListeners()),
      );
    }
    _channel = channel.subscribe();
  }

  void _startSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(_syncEvery, (_) {
      unawaited(syncNow().then((_) => notifyListeners()));
    });
  }

  void _stopSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  @override
  void dispose() {
    _stopSyncLoop();
    _connectivity?.cancel();
    _channel?.unsubscribe();
    super.dispose();
  }
}

enum ExpenseType { oneTime, recurring }

enum SplitType { equal, custom, payerOnly }

enum PaymentMethod { upi, cash, card, bank, other }

extension ExpenseTypeX on ExpenseType {
  String get db => this == ExpenseType.recurring ? 'recurring' : 'one_time';
  String get label => this == ExpenseType.recurring ? 'Recurring' : 'One-time';

  static ExpenseType parse(String? value) =>
      value == 'recurring' ? ExpenseType.recurring : ExpenseType.oneTime;
}

extension SplitTypeX on SplitType {
  String get db {
    switch (this) {
      case SplitType.equal:
        return 'equal';
      case SplitType.custom:
        return 'custom';
      case SplitType.payerOnly:
        return 'payer_only';
    }
  }

  String get label {
    switch (this) {
      case SplitType.equal:
        return 'Split equally';
      case SplitType.custom:
        return 'Custom split';
      case SplitType.payerOnly:
        return 'Payer only';
    }
  }

  static SplitType parse(String? value) {
    switch (value) {
      case 'custom':
        return SplitType.custom;
      case 'payer_only':
        return SplitType.payerOnly;
      default:
        return SplitType.equal;
    }
  }
}

class Profile {
  const Profile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.avatarColor,
  });

  final String id;
  final String email;
  final String displayName;
  final String avatarColor;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'display_name': displayName,
        'avatar_color': avatarColor,
      };

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        email: json['email'] as String,
        displayName: json['display_name'] as String,
        avatarColor: json['avatar_color'] as String? ?? '#C86B4E',
      );

  Profile copyWith({String? displayName}) => Profile(
        id: id,
        email: email,
        displayName: displayName ?? this.displayName,
        avatarColor: avatarColor,
      );
}

class Category {
  const Category({
    required this.id,
    required this.groupId,
    required this.name,
    required this.icon,
    required this.color,
    this.parentId,
    this.isSystem = false,
  });

  final String id;
  final String groupId;
  final String name;
  final String icon;
  final String color;
  final String? parentId;
  final bool isSystem;

  bool get isRoot => parentId == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'name': name,
        'icon': icon,
        'color': color,
        'parent_id': parentId,
        'is_system': isSystem,
      };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        groupId: json['group_id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String? ?? 'category',
        color: json['color'] as String? ?? '#C86B4E',
        parentId: json['parent_id'] as String?,
        isSystem: json['is_system'] as bool? ?? false,
      );
}

class ExpenseSplit {
  const ExpenseSplit({required this.userId, required this.amount});

  final String userId;
  final double amount;

  Map<String, dynamic> toJson() => {'user_id': userId, 'amount': amount};

  factory ExpenseSplit.fromJson(Map<String, dynamic> json) => ExpenseSplit(
        userId: json['user_id'] as String,
        amount: (json['amount'] as num).toDouble(),
      );
}

class Expense {
  const Expense({
    required this.id,
    required this.groupId,
    required this.amount,
    required this.currency,
    required this.categoryId,
    required this.description,
    required this.expenseDate,
    required this.type,
    required this.addedBy,
    required this.paidBy,
    required this.splitType,
    required this.createdAt,
    this.subcategory,
    this.paymentMethod,
    this.receiptPath,
    this.recurringTemplateId,
    this.splits = const [],
  });

  final String id;
  final String groupId;
  final double amount;
  final String currency;
  final String categoryId;
  final String? subcategory;
  final String description;
  final DateTime expenseDate;
  final ExpenseType type;
  final String addedBy;
  final String paidBy;
  final String? paymentMethod;
  final String? receiptPath;
  final SplitType splitType;
  final String? recurringTemplateId;
  final DateTime createdAt;
  final List<ExpenseSplit> splits;

  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'amount': amount,
        'currency': currency,
        'category_id': categoryId,
        'subcategory': subcategory,
        'description': description,
        'expense_date': expenseDate.toIso8601String().split('T').first,
        'type': type.db,
        'added_by': addedBy,
        'paid_by': paidBy,
        'payment_method': paymentMethod,
        'receipt_path': receiptPath,
        'split_type': splitType.db,
        'recurring_template_id': recurringTemplateId,
        'created_at': createdAt.toIso8601String(),
        'splits': splits.map((s) => s.toJson()).toList(),
      };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        groupId: json['group_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'INR',
        categoryId: json['category_id'] as String,
        subcategory: json['subcategory'] as String?,
        description: json['description'] as String? ?? '',
        expenseDate: DateTime.parse(json['expense_date'] as String),
        type: ExpenseTypeX.parse(json['type'] as String?),
        addedBy: json['added_by'] as String,
        paidBy: json['paid_by'] as String,
        paymentMethod: json['payment_method'] as String?,
        receiptPath: json['receipt_path'] as String?,
        splitType: SplitTypeX.parse(json['split_type'] as String?),
        recurringTemplateId: json['recurring_template_id'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
        splits: ((json['splits'] ?? json['expense_splits']) as List?)
                ?.map((e) => ExpenseSplit.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
      );

  Expense copyWith({
    double? amount,
    String? categoryId,
    String? subcategory,
    String? description,
    DateTime? expenseDate,
    ExpenseType? type,
    String? addedBy,
    String? paidBy,
    String? paymentMethod,
    String? receiptPath,
    SplitType? splitType,
    List<ExpenseSplit>? splits,
  }) {
    return Expense(
      id: id,
      groupId: groupId,
      amount: amount ?? this.amount,
      currency: currency,
      categoryId: categoryId ?? this.categoryId,
      subcategory: subcategory ?? this.subcategory,
      description: description ?? this.description,
      expenseDate: expenseDate ?? this.expenseDate,
      type: type ?? this.type,
      addedBy: addedBy ?? this.addedBy,
      paidBy: paidBy ?? this.paidBy,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      receiptPath: receiptPath ?? this.receiptPath,
      splitType: splitType ?? this.splitType,
      recurringTemplateId: recurringTemplateId,
      createdAt: createdAt,
      splits: splits ?? this.splits,
    );
  }
}

class RecurringTemplate {
  const RecurringTemplate({
    required this.id,
    required this.groupId,
    required this.amount,
    required this.currency,
    required this.categoryId,
    required this.description,
    required this.paidBy,
    required this.splitType,
    required this.dayOfMonth,
    required this.isActive,
    required this.createdBy,
    this.subcategory,
    this.paymentMethod,
  });

  final String id;
  final String groupId;
  final double amount;
  final String currency;
  final String categoryId;
  final String? subcategory;
  final String description;
  final String paidBy;
  final String? paymentMethod;
  final SplitType splitType;
  final int dayOfMonth;
  final bool isActive;
  final String createdBy;

  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'amount': amount,
        'currency': currency,
        'category_id': categoryId,
        'subcategory': subcategory,
        'description': description,
        'paid_by': paidBy,
        'payment_method': paymentMethod,
        'split_type': splitType.db,
        'day_of_month': dayOfMonth,
        'is_active': isActive,
        'created_by': createdBy,
      };

  factory RecurringTemplate.fromJson(Map<String, dynamic> json) =>
      RecurringTemplate(
        id: json['id'] as String,
        groupId: json['group_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'INR',
        categoryId: json['category_id'] as String,
        subcategory: json['subcategory'] as String?,
        description: json['description'] as String? ?? '',
        paidBy: json['paid_by'] as String,
        paymentMethod: json['payment_method'] as String?,
        splitType: SplitTypeX.parse(json['split_type'] as String?),
        dayOfMonth: json['day_of_month'] as int? ?? 1,
        isActive: json['is_active'] as bool? ?? true,
        createdBy: json['created_by'] as String,
      );

  RecurringTemplate copyWith({bool? isActive, double? amount, String? paidBy}) =>
      RecurringTemplate(
        id: id,
        groupId: groupId,
        amount: amount ?? this.amount,
        currency: currency,
        categoryId: categoryId,
        subcategory: subcategory,
        description: description,
        paidBy: paidBy ?? this.paidBy,
        paymentMethod: paymentMethod,
        splitType: splitType,
        dayOfMonth: dayOfMonth,
        isActive: isActive ?? this.isActive,
        createdBy: createdBy,
      );
}

class Settlement {
  const Settlement({
    required this.id,
    required this.groupId,
    required this.fromUser,
    required this.toUser,
    required this.amount,
    required this.settledAt,
    required this.createdBy,
    this.note,
  });

  final String id;
  final String groupId;
  final String fromUser;
  final String toUser;
  final double amount;
  final String? note;
  final DateTime settledAt;
  final String createdBy;

  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'from_user': fromUser,
        'to_user': toUser,
        'amount': amount,
        'note': note,
        'settled_at': settledAt.toIso8601String(),
        'created_by': createdBy,
      };

  factory Settlement.fromJson(Map<String, dynamic> json) => Settlement(
        id: json['id'] as String,
        groupId: json['group_id'] as String,
        fromUser: json['from_user'] as String,
        toUser: json['to_user'] as String,
        amount: (json['amount'] as num).toDouble(),
        note: json['note'] as String?,
        settledAt: DateTime.parse(json['settled_at'] as String),
        createdBy: json['created_by'] as String,
      );
}

class ExpenseFilters {
  const ExpenseFilters({
    this.query = '',
    this.categoryId,
    this.paidBy,
    this.addedBy,
    this.type,
    this.start,
    this.end,
    this.minAmount,
    this.maxAmount,
  });

  final String query;
  final String? categoryId;
  final String? paidBy;
  final String? addedBy;
  final ExpenseType? type;
  final DateTime? start;
  final DateTime? end;
  final double? minAmount;
  final double? maxAmount;

  bool get hasActive =>
      query.isNotEmpty ||
      categoryId != null ||
      paidBy != null ||
      addedBy != null ||
      type != null ||
      start != null ||
      end != null ||
      minAmount != null ||
      maxAmount != null;

  ExpenseFilters copyWith({
    String? query,
    String? categoryId,
    String? paidBy,
    String? addedBy,
    ExpenseType? type,
    DateTime? start,
    DateTime? end,
    double? minAmount,
    double? maxAmount,
    bool clearCategory = false,
    bool clearPaidBy = false,
    bool clearAddedBy = false,
    bool clearType = false,
    bool clearDates = false,
    bool clearAmounts = false,
  }) {
    return ExpenseFilters(
      query: query ?? this.query,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      paidBy: clearPaidBy ? null : (paidBy ?? this.paidBy),
      addedBy: clearAddedBy ? null : (addedBy ?? this.addedBy),
      type: clearType ? null : (type ?? this.type),
      start: clearDates ? null : (start ?? this.start),
      end: clearDates ? null : (end ?? this.end),
      minAmount: clearAmounts ? null : (minAmount ?? this.minAmount),
      maxAmount: clearAmounts ? null : (maxAmount ?? this.maxAmount),
    );
  }

  bool matches(Expense expense, {String? categoryName}) {
    if (query.isNotEmpty) {
      final hay = '${expense.description} ${categoryName ?? ''} ${expense.subcategory ?? ''}'
          .toLowerCase();
      if (!hay.contains(query.toLowerCase())) return false;
    }
    if (categoryId != null && expense.categoryId != categoryId) return false;
    if (paidBy != null && expense.paidBy != paidBy) return false;
    if (addedBy != null && expense.addedBy != addedBy) return false;
    if (type != null && expense.type != type) return false;
    if (start != null && expense.expenseDate.isBefore(start!)) return false;
    if (end != null && expense.expenseDate.isAfter(end!)) return false;
    if (minAmount != null && expense.amount < minAmount!) return false;
    if (maxAmount != null && expense.amount > maxAmount!) return false;
    return true;
  }
}

class SettleSuggestion {
  const SettleSuggestion({
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
  });

  final String fromUserId;
  final String toUserId;
  final double amount;
}

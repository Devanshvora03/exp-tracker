import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/category_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/empty_state.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

class ExpenseListScreen extends ConsumerStatefulWidget {
  const ExpenseListScreen({super.key});

  @override
  ConsumerState<ExpenseListScreen> createState() => _ExpenseListScreenState();
}

class _ExpenseListScreenState extends ConsumerState<ExpenseListScreen> {
  final _search = TextEditingController();
  ExpenseFilters _filters = const ExpenseFilters();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    final filters = _filters.copyWith(query: _search.text);
    final items = ledger.expenses.where((expense) {
      return filters.matches(
        expense,
        categoryName: ledger.categoryById(expense.categoryId)?.name,
      );
    }).toList()
      ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));

    final stone = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkStone
        : AppColors.stone;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'Expenses',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: 'Search notes or categories',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Filters',
                    onPressed: () => _openFilters(context),
                    icon: Icon(
                      Icons.tune,
                      color: _filters.hasActive ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (_filters.hasActive)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _filters = const ExpenseFilters()),
                    child: const Text('Clear filters'),
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: ledger.refresh,
                child: items.isEmpty
                    ? ListView(
                        children: [
                          EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: filters.hasActive ? 'No matches' : 'No expenses yet',
                            message: filters.hasActive
                                ? 'Try a wider date, category, or amount.'
                                : 'Add the first shared expense for the household.',
                            actionLabel: filters.hasActive ? null : 'Add expense',
                            onAction: filters.hasActive ? null : () => context.push('/expenses/new'),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final expense = items[index];
                          final category = ledger.categoryById(expense.categoryId);
                          final payer = ledger.memberById(expense.paidBy);
                          return Material(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => context.push('/expenses/${expense.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: parseHex(category?.color ?? '#1B8A6B')
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        categoryIcon(category?.icon ?? ''),
                                        color: parseHex(category?.color ?? '#1B8A6B'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            expense.description.isEmpty
                                                ? (category?.name ?? 'Expense')
                                                : expense.description,
                                            style: const TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${category?.name ?? 'Other'} · ${payer?.displayName ?? 'Unknown'} · ${DateFormat.MMMd().format(expense.expenseDate)}',
                                            style: TextStyle(color: stone, fontSize: 13),
                                          ),
                                          if (expense.type == ExpenseType.recurring)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 4),
                                              child: Text(
                                                'Recurring',
                                                style: TextStyle(
                                                  color: Theme.of(context).colorScheme.secondary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatMoney(expense.amount, currency: expense.currency),
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFilters(BuildContext context) async {
    final ledger = ref.read(ledgerProvider);
    final result = await showModalBottomSheet<ExpenseFilters>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (context) => _FilterSheet(initial: _filters, members: ledger.members, categories: ledger.rootCategories),
    );
    if (result != null) setState(() => _filters = result);
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initial,
    required this.members,
    required this.categories,
  });

  final ExpenseFilters initial;
  final List<Profile> members;
  final List<Category> categories;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ExpenseFilters filters;
  final _min = TextEditingController();
  final _max = TextEditingController();

  @override
  void initState() {
    super.initState();
    filters = widget.initial;
    _min.text = filters.minAmount?.toStringAsFixed(0) ?? '';
    _max.text = filters.maxAmount?.toStringAsFixed(0) ?? '';
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Filters', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            const Text('Category'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Any'),
                  selected: filters.categoryId == null,
                  onSelected: (_) => setState(() => filters = filters.copyWith(clearCategory: true)),
                ),
                for (final category in widget.categories)
                  ChoiceChip(
                    label: Text(category.name),
                    selected: filters.categoryId == category.id,
                    onSelected: (_) => setState(() => filters = filters.copyWith(categoryId: category.id)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Paid by'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Anyone'),
                  selected: filters.paidBy == null,
                  onSelected: (_) => setState(() => filters = filters.copyWith(clearPaidBy: true)),
                ),
                for (final member in widget.members)
                  ChoiceChip(
                    label: Text(member.displayName),
                    selected: filters.paidBy == member.id,
                    onSelected: (_) => setState(() => filters = filters.copyWith(paidBy: member.id)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Added by'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Anyone'),
                  selected: filters.addedBy == null,
                  onSelected: (_) => setState(() => filters = filters.copyWith(clearAddedBy: true)),
                ),
                for (final member in widget.members)
                  ChoiceChip(
                    label: Text(member.displayName),
                    selected: filters.addedBy == member.id,
                    onSelected: (_) => setState(() => filters = filters.copyWith(addedBy: member.id)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Type'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: filters.type == null,
                  onSelected: (_) => setState(() => filters = filters.copyWith(clearType: true)),
                ),
                ChoiceChip(
                  label: const Text('One-time'),
                  selected: filters.type == ExpenseType.oneTime,
                  onSelected: (_) => setState(() => filters = filters.copyWith(type: ExpenseType.oneTime)),
                ),
                ChoiceChip(
                  label: const Text('Recurring'),
                  selected: filters.type == ExpenseType.recurring,
                  onSelected: (_) => setState(() => filters = filters.copyWith(type: ExpenseType.recurring)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Min amount'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Max amount'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                final now = DateTime.now();
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(now.year + 1),
                  initialDateRange: filters.start == null
                      ? null
                      : DateTimeRange(start: filters.start!, end: filters.end ?? filters.start!),
                );
                if (range == null) return;
                setState(() {
                  filters = filters.copyWith(start: range.start, end: range.end);
                });
              },
              child: Text(filters.start == null
                  ? 'Date range'
                  : '${DateFormat.MMMd().format(filters.start!)} – ${DateFormat.MMMd().format(filters.end ?? filters.start!)}'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  filters.copyWith(
                    minAmount: double.tryParse(_min.text),
                    maxAmount: double.tryParse(_max.text),
                    clearAmounts: _min.text.isEmpty && _max.text.isEmpty,
                  ),
                );
              },
              child: const Text('Apply filters'),
            ),
          ],
        ),
      ),
    );
  }
}

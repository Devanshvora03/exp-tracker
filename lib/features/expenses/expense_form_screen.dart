import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/models.dart';
import '../../state/providers.dart';

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.expenseId});

  final String? expenseId;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _categoryId;
  String? _subcategory;
  DateTime _date = DateTime.now();
  ExpenseType _type = ExpenseType.oneTime;
  String? _paidBy;
  String _method = 'UPI';
  String? _receiptPath;
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _hydrate() {
    if (_loaded) return;
    final ledger = ref.read(ledgerProvider);
    final existing = widget.expenseId == null
        ? null
        : ledger.expenses.cast<Expense?>().firstWhere(
              (e) => e?.id == widget.expenseId,
              orElse: () => null,
            );
    _categoryId ??= ledger.rootCategories.isEmpty ? null : ledger.rootCategories.first.id;
    _paidBy ??= ledger.currentUser?.id ?? (ledger.members.isEmpty ? null : ledger.members.first.id);
    if (existing != null) {
      _amount.text = existing.amount.toStringAsFixed(existing.amount % 1 == 0 ? 0 : 2);
      _note.text = existing.description;
      _categoryId = existing.categoryId;
      _subcategory = existing.subcategory;
      _date = existing.expenseDate;
      _type = existing.type;
      _paidBy = existing.paidBy;
      _method = existing.paymentMethod ?? 'UPI';
      _receiptPath = existing.receiptPath;
    }
    _loaded = true;
  }

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    _hydrate();
    final editing = widget.expenseId != null;
    final children = _categoryId == null ? <Category>[] : ledger.childrenOf(_categoryId!);

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit expense' : 'Add expense'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Delete expense',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: Theme.of(context).textTheme.headlineMedium,
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: ledger.currency == 'INR' ? '₹ ' : '${ledger.currency} ',
              ),
              validator: (value) {
                final amount = double.tryParse(value ?? '');
                if (amount == null || amount <= 0) return 'Enter an amount greater than zero.';
                return null;
              },
            ),
            const SizedBox(height: 20),
            const Text('Category'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in ledger.rootCategories)
                  ChoiceChip(
                    label: Text(category.name),
                    selected: _categoryId == category.id,
                    onSelected: (_) => setState(() {
                      _categoryId = category.id;
                      _subcategory = null;
                    }),
                  ),
              ],
            ),
            if (children.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Tag'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final child in children)
                    ChoiceChip(
                      label: Text(child.name),
                      selected: _subcategory == child.name,
                      onSelected: (_) => setState(() {
                        _subcategory = _subcategory == child.name ? null : child.name;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'What was this for?',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Add a short note.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Date'),
              subtitle: Text(MaterialLocalizations.of(context).formatFullDate(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            const SizedBox(height: 8),
            SegmentedButton<ExpenseType>(
              segments: const [
                ButtonSegment(value: ExpenseType.oneTime, label: Text('One-time')),
                ButtonSegment(value: ExpenseType.recurring, label: Text('Monthly')),
              ],
              selected: {_type},
              onSelectionChanged: (value) => setState(() => _type = value.first),
            ),
            const SizedBox(height: 20),
            const Text('Paid by'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final member in ledger.members)
                  ChoiceChip(
                    label: Text(member.displayName),
                    selected: _paidBy == member.id,
                    onSelected: (_) => setState(() => _paidBy = member.id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Added by ${ledger.currentUser?.displayName ?? 'you'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Payment method'),
              items: const [
                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                DropdownMenuItem(value: 'Card', child: Text('Card')),
                DropdownMenuItem(value: 'Bank', child: Text('Bank transfer')),
                DropdownMenuItem(value: 'Other', child: Text('Other')),
              ],
              onChanged: (value) => setState(() => _method = value ?? 'UPI'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickReceipt,
              icon: const Icon(Icons.receipt_outlined),
              label: Text(_receiptPath == null ? 'Attach receipt' : 'Receipt attached'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : editing ? 'Save changes' : 'Add expense'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickReceipt() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (file == null) return;
    setState(() => _receiptPath = file.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _paidBy == null) return;
    final ledger = ref.read(ledgerProvider);
    final amount = double.parse(_amount.text);
    setState(() => _saving = true);
    await ledger.saveExpense(
      id: widget.expenseId,
      amount: amount,
      categoryId: _categoryId!,
      subcategory: _subcategory,
      description: _note.text,
      date: _date,
      type: _type,
      paidBy: _paidBy!,
      paymentMethod: _method,
      receiptPath: _receiptPath,
      splitType: SplitType.payerOnly,
      splits: const [],
      alsoRecurring: _type == ExpenseType.recurring,
      dayOfMonth: _date.day.clamp(1, 28),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(widget.expenseId == null ? 'Expense added' : 'Expense saved')),
    );
    context.pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: const Text('This removes it for everyone in the household.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || widget.expenseId == null) return;
    await ref.read(ledgerProvider).deleteExpense(widget.expenseId!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expense deleted')));
    context.pop();
  }
}

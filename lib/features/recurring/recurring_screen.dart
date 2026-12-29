import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/money.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../state/providers.dart';

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(ledgerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recurring bills')),
      body: ledger.templates.isEmpty
          ? const EmptyState(
              icon: Icons.autorenew,
              title: 'No monthly bills yet',
              message: 'Mark an expense as monthly when you add it, and it will live here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                FilledButton.icon(
                  onPressed: () async {
                    final count = await ledger.generateRecurring();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(count == 0
                            ? 'This month is already up to date.'
                            : 'Added $count recurring ${count == 1 ? 'expense' : 'expenses'}.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Generate this month'),
                ),
                const SizedBox(height: 16),
                for (final template in ledger.templates) ...[
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(template.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 4),
                              Text(
                                '${formatMoney(template.amount, currency: template.currency)} · day ${template.dayOfMonth} · ${ledger.memberById(template.paidBy)?.displayName ?? 'Unknown'}',
                              ),
                              if (template.subcategory != null)
                                Text(template.subcategory!, style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Switch(
                          value: template.isActive,
                          onChanged: (value) => ledger.toggleTemplate(template.id, value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

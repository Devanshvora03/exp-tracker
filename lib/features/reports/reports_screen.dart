import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/category_icons.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/period_selector.dart';
import '../../state/providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DatePeriod _period = DatePeriod.thisMonth();

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    final rows = ledger.expensesIn(_period);
    final total = rows.fold<double>(0, (sum, e) => sum + e.amount);
    final byCategory = ledger.categoryTotals(_period);
    final months = List.generate(6, (index) {
      final date = DateTime(DateTime.now().year, DateTime.now().month - (5 - index), 1);
      final end = DateTime(date.year, date.month + 1, 0);
      final period = DatePeriod(start: date, end: end, preset: PeriodPreset.custom);
      final sum = ledger.expensesIn(period).fold<double>(0, (a, e) => a + e.amount);
      return MapEntry(DateFormat.MMM().format(date), sum);
    });
    final max = months.map((e) => e.value).fold<double>(1, (a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            tooltip: 'Export CSV',
            onPressed: () {
              final csv = ledger.exportCsv(_period);
              Share.share(csv, subject: 'Hearth expenses ${_period.label}');
            },
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          PeriodSelector(period: _period, onChanged: (value) => setState(() => _period = value)),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_period.label),
                const SizedBox(height: 6),
                Text(
                  formatMoney(total, currency: ledger.currency),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text('${rows.length} expenses'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Last 6 months', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          AppCard(
            child: SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  maxY: max * 1.2,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= months.length) return const SizedBox.shrink();
                          return Text(months[index].key, style: const TextStyle(fontSize: 11));
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < months.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: months[i].value,
                            width: 18,
                            borderRadius: BorderRadius.circular(6),
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Category share', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          for (final entry in (byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(categoryIcon(ledger.categoryById(entry.key)?.icon ?? '')),
                    const SizedBox(width: 12),
                    Expanded(child: Text(ledger.categoryById(entry.key)?.name ?? 'Other')),
                    Text(
                      total == 0
                          ? formatMoney(entry.value, currency: ledger.currency)
                          : '${formatMoney(entry.value, currency: ledger.currency)}  ·  ${(entry.value / total * 100).round()}%',
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

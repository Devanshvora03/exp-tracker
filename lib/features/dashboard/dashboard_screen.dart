import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/category_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/member_avatar.dart';
import '../../core/widgets/period_selector.dart';
import '../../state/providers.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DatePeriod _period = DatePeriod.thisMonth();

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    if (!ledger.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final rows = ledger.expensesIn(_period);
    final total = rows.fold<double>(0, (sum, e) => sum + e.amount);
    final byCategory = ledger.categoryTotals(_period);
    final paid = ledger.paidByIn(_period);
    final stone = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkStone
        : AppColors.stone;
    final name = ledger.currentUser?.displayName ?? 'there';

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: ledger.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              Row(
                children: [
                  const AppLogo(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE, d MMMM').format(DateTime.now()),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: stone),
                        ),
                        Text(
                          'Hello, $name',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              PeriodSelector(
                period: _period,
                onChanged: (value) => setState(() => _period = value),
              ),
              const SizedBox(height: 20),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spent', style: TextStyle(color: stone)),
                    const SizedBox(height: 6),
                    Text(
                      formatMoney(total, currency: ledger.currency),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            letterSpacing: -1.2,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 48,
                      height: 3,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${rows.length} ${rows.length == 1 ? 'expense' : 'expenses'} · ${ledger.modeLabel}',
                      style: TextStyle(color: stone),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Who paid', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final member in ledger.members) ...[
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MemberAvatar(profile: member, size: 32),
                            const SizedBox(height: 10),
                            Text(member.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              formatMoneyCompact(paid[member.id] ?? 0, currency: ledger.currency),
                              style: TextStyle(color: stone),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (member != ledger.members.last) const SizedBox(width: 10),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              Text('By category', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              if (byCategory.isEmpty)
                const AppCard(
                  child: EmptyState(
                    icon: Icons.pie_chart_outline,
                    title: 'Nothing in this period',
                    message: 'Add an expense and it will show up here for everyone.',
                  ),
                )
              else
                AppCard(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 200,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 52,
                            sections: [
                              for (final entry in byCategory.entries)
                                PieChartSectionData(
                                  value: entry.value,
                                  color: parseHex(ledger.categoryById(entry.key)?.color ?? '#1B8A6B'),
                                  radius: 28,
                                  showTitle: false,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final entry in (byCategory.entries.toList()
                        ..sort((a, b) => b.value.compareTo(a.value))))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                categoryIcon(ledger.categoryById(entry.key)?.icon ?? ''),
                                size: 18,
                                color: parseHex(ledger.categoryById(entry.key)?.color ?? '#1B8A6B'),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(ledger.categoryById(entry.key)?.name ?? 'Other')),
                              Text(formatMoney(entry.value, currency: ledger.currency)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if (byCategory.isNotEmpty) _CategoryBars(totals: byCategory, currency: ledger.currency),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryBars extends ConsumerWidget {
  const _CategoryBars({required this.totals, required this.currency});

  final Map<String, double> totals;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(ledgerProvider);
    final entries = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = entries.take(6).toList();
    final max = top.first.value;
    return AppCard(
      child: SizedBox(
        height: 180,
        child: BarChart(
          BarChartData(
            maxY: max * 1.15,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= top.length) return const SizedBox.shrink();
                    final name = ledger.categoryById(top[index].key)?.name ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        name.length > 8 ? name.substring(0, 8) : name,
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < top.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: top[i].value,
                      width: 16,
                      borderRadius: BorderRadius.circular(6),
                      color: parseHex(ledger.categoryById(top[i].key)?.color ?? '#1B8A6B'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

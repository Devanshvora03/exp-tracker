import 'package:flutter/material.dart';

import '../utils/dates.dart';

class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.period,
    required this.onChanged,
  });

  final DatePeriod period;
  final ValueChanged<DatePeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(context, 'This month', PeriodPreset.thisMonth, DatePeriod.thisMonth()),
          const SizedBox(width: 8),
          _chip(context, 'Last month', PeriodPreset.lastMonth, DatePeriod.lastMonth()),
          const SizedBox(width: 8),
          ActionChip(
            label: Text(period.preset == PeriodPreset.custom ? period.label : 'Custom'),
            avatar: const Icon(Icons.date_range, size: 18),
            onPressed: () async {
              final range = await pickRange(context, period);
              if (range == null) return;
              onChanged(DatePeriod(
                start: DateTime(range.start.year, range.start.month, range.start.day),
                end: DateTime(range.end.year, range.end.month, range.end.day),
                preset: PeriodPreset.custom,
              ));
            },
          ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, PeriodPreset preset, DatePeriod value) {
    final selected = period.preset == preset;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onChanged(value),
    );
  }
}

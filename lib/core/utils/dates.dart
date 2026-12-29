import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum PeriodPreset { thisMonth, lastMonth, custom }

class DatePeriod {
  const DatePeriod({
    required this.start,
    required this.end,
    required this.preset,
  });

  final DateTime start;
  final DateTime end;
  final PeriodPreset preset;

  factory DatePeriod.thisMonth([DateTime? now]) {
    final n = now ?? DateTime.now();
    return DatePeriod(
      start: DateTime(n.year, n.month, 1),
      end: DateTime(n.year, n.month + 1, 0),
      preset: PeriodPreset.thisMonth,
    );
  }

  factory DatePeriod.lastMonth([DateTime? now]) {
    final n = now ?? DateTime.now();
    final start = DateTime(n.year, n.month - 1, 1);
    return DatePeriod(
      start: start,
      end: DateTime(start.year, start.month + 1, 0),
      preset: PeriodPreset.lastMonth,
    );
  }

  bool contains(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  String get label {
    switch (preset) {
      case PeriodPreset.thisMonth:
        return 'This month';
      case PeriodPreset.lastMonth:
        return 'Last month';
      case PeriodPreset.custom:
        return '${DateFormat.MMMd().format(start)} – ${DateFormat.MMMd().format(end)}';
    }
  }
}

String formatDay(DateTime date) => DateFormat.MMMd().format(date);
String formatFullDay(DateTime date) => DateFormat.yMMMEd().format(date);
String monthKey(DateTime date) => DateFormat('yyyy-MM').format(date);

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

Future<DateTimeRange?> pickRange(BuildContext context, DatePeriod current) {
  return showDateRangePicker(
    context: context,
    firstDate: DateTime(2020),
    lastDate: DateTime.now().add(const Duration(days: 365)),
    initialDateRange: DateTimeRange(start: current.start, end: current.end),
  );
}

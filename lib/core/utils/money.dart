import 'package:intl/intl.dart';

String formatMoney(num amount, {String currency = 'INR'}) {
  final format = NumberFormat.currency(
    locale: currency == 'INR' ? 'en_IN' : 'en_US',
    symbol: currency == 'INR' ? '₹' : '$currency ',
    decimalDigits: (amount - amount.roundToDouble()).abs() < 0.001 ? 0 : 2,
  );
  return format.format(amount);
}

String formatMoneyCompact(num amount, {String currency = 'INR'}) {
  if (amount.abs() >= 100000) {
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    return '$symbol${(amount / 100000).toStringAsFixed(1)}L';
  }
  return formatMoney(amount, currency: currency);
}

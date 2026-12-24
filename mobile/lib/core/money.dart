import 'package:intl/intl.dart';

/// Like "400 EGP" or "400 ج.م".
String money(double amount, String currency, String languageCode) {
  final number = NumberFormat(amount == amount.roundToDouble() ? '#,##0' : '#,##0.00', 'en').format(amount);
  return '$number ${languageCode == 'ar' && currency == 'EGP' ? 'ج.م' : currency}';
}

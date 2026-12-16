// lib/core/utils/currency_formatter.dart
import 'package:intl/intl.dart';

class CurrencyFormatter {
  static String format(int minorUnits, {String symbol = 'Rs.', String locale = 'en_PK'}) {
    final major = minorUnits / 100.0;
    return '$symbol ${NumberFormat('#,##0.00', locale).format(major)}';
  }

  static String formatCompact(int minorUnits, {String symbol = 'Rs.'}) {
    final major = minorUnits / 100.0;
    if (major >= 1000000) {
      return '$symbol ${(major / 1000000).toStringAsFixed(1)}M';
    } else if (major >= 1000) {
      return '$symbol ${(major / 1000).toStringAsFixed(1)}K';
    }
    return '$symbol ${NumberFormat('#,##0.00').format(major)}';
  }

  static int toMinor(double major) => (major * 100).round();
  static double toMajor(int minor) => minor / 100.0;
  static String toDisplayString(int minor) => toMajor(minor).toStringAsFixed(2);
}

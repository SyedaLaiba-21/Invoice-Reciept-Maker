// lib/core/utils/date_formatter.dart
import 'package:intl/intl.dart';

class DateFormatter {
  static final _displayFormat = DateFormat('dd MMM yyyy');
  static final _inputFormat = DateFormat('dd/MM/yyyy');
  static final _isoFormat = DateFormat('yyyy-MM-dd');

  static String display(DateTime dt) => _displayFormat.format(dt);
  static String input(DateTime dt) => _inputFormat.format(dt);
  static String iso(DateTime dt) => _isoFormat.format(dt);

  static DateTime startOfDay(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  static DateTime startOfMonth(DateTime dt) =>
      DateTime(dt.year, dt.month, 1);

  static DateTime endOfMonth(DateTime dt) =>
      DateTime(dt.year, dt.month + 1, 0, 23, 59, 59);
}

// lib/core/utils/validators.dart
class Validators {
  static String? required(String? v, [String label = 'Field']) {
    if (v == null || v.trim().isEmpty) return '$label is required';
    return null;
  }

  static String? positiveNumber(String? v, [String label = 'Value']) {
    if (v == null || v.isEmpty) return '$label is required';
    final n = double.tryParse(v);
    if (n == null) return 'Enter a valid number';
    if (n <= 0) return '$label must be greater than 0';
    return null;
  }

  static String? nonNegativeNumber(String? v, [String label = 'Value']) {
    if (v == null || v.isEmpty) return '$label is required';
    final n = double.tryParse(v);
    if (n == null) return 'Enter a valid number';
    if (n < 0) return '$label cannot be negative';
    return null;
  }

  static String? email(String? v) {
    if (v == null || v.isEmpty) return null;
    final r = RegExp(r'^[\w\.\+\-]+@[a-zA-Z0-9\-]+\.[a-zA-Z]{2,}$');
    if (!r.hasMatch(v)) return 'Enter a valid email';
    return null;
  }

  static String? phone(String? v) {
    if (v == null || v.isEmpty) return null;
    final r = RegExp(r'^\+?[\d\s\-\(\)]{7,15}$');
    if (!r.hasMatch(v)) return 'Enter a valid phone number';
    return null;
  }

  static String? taxRate(String? v) {
    if (v == null || v.isEmpty) return null;
    final n = double.tryParse(v);
    if (n == null || n < 0 || n > 100) return 'Tax rate must be 0-100';
    return null;
  }
}

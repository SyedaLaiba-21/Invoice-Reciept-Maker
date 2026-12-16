// lib/shared/enums/payment_method.dart
enum PaymentMethod {
  cash,
  bankTransfer,
  jazzCash,
  easypaisa,
  other;

  String get displayName {
    switch (this) {
      case cash: return 'Cash';
      case bankTransfer: return 'Bank Transfer';
      case jazzCash: return 'JazzCash';
      case easypaisa: return 'Easypaisa';
      case other: return 'Other';
    }
  }

  String get dbValue {
    switch (this) {
      case cash: return 'cash';
      case bankTransfer: return 'bank_transfer';
      case jazzCash: return 'jazzcash';
      case easypaisa: return 'easypaisa';
      case other: return 'other';
    }
  }

  static PaymentMethod fromString(String s) {
    return PaymentMethod.values.firstWhere(
      (e) => e.dbValue == s,
      orElse: () => PaymentMethod.cash,
    );
  }
}

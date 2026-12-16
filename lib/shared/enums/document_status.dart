// lib/shared/enums/document_status.dart
enum DocumentStatus {
  draft,
  unpaid,
  partiallyPaid,
  paid,
  overdue,
  cancelled,
  sent,
  accepted,
  rejected,
  converted,
  expired;

  String get displayName {
    switch (this) {
      case draft:
        return 'Draft';
      case unpaid:
        return 'Unpaid';
      case partiallyPaid:
        return 'Partially Paid';
      case paid:
        return 'Paid';
      case overdue:
        return 'Overdue';
      case cancelled:
        return 'Cancelled';
      case sent:
        return 'Sent';
      case accepted:
        return 'Accepted';
      case rejected:
        return 'Rejected';
      case converted:
        return 'Converted';
      case expired:
        return 'Expired';
    }
  }

  static DocumentStatus fromString(String s) {
    // Handle snake_case DB values alongside camelCase enum names
    switch (s) {
      case 'partially_paid':
        return DocumentStatus.partiallyPaid;
      case 'draft':
        return DocumentStatus.draft;
      case 'unpaid':
        return DocumentStatus.unpaid;
      case 'paid':
        return DocumentStatus.paid;
      case 'overdue':
        return DocumentStatus.overdue;
      case 'cancelled':
        return DocumentStatus.cancelled;
      case 'sent':
        return DocumentStatus.sent;
      case 'accepted':
        return DocumentStatus.accepted;
      case 'rejected':
        return DocumentStatus.rejected;
      case 'converted':
        return DocumentStatus.converted;
      case 'expired':
        return DocumentStatus.expired;
      default:
        return DocumentStatus.values.firstWhere(
          (e) => e.name == s,
          orElse: () => DocumentStatus.draft,
        );
    }
  }

  /// Derives the effective invoice status from stored status + due date.
  static DocumentStatus effectiveInvoiceStatus({
    required String storedStatus,
    required DateTime dueDate,
    DateTime? referenceNow,
  }) {
    final parsed = fromString(storedStatus);
    if (parsed == unpaid || parsed == partiallyPaid) {
      final now = referenceNow ?? DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      if (dueDate.isBefore(todayStart)) {
        return overdue;
      }
    }
    return parsed;
  }
}

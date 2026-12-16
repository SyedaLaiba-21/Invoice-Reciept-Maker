// lib/shared/models/document_totals.dart
/// Deterministic financial math engine.
/// All monetary values are integer minor units (e.g. paisa).
/// Calculation order: subtotal -> item discounts -> document discount -> tax -> total
class DocumentTotals {
  const DocumentTotals({
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
  });

  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;

  int get taxableMinor => subtotalMinor - discountMinor;

  /// Compute from list of line items + document discount + document tax %
  static DocumentTotals compute({
    required List<LineItemInput> items,
    int documentDiscountMinor = 0,
    double documentDiscountPercent = 0.0,
    double documentTaxPercent = 0.0,
  }) {
    int subtotal = 0;
    for (final item in items) {
      subtotal += item.lineTotal;
    }

    // Apply document discount (fixed takes precedence if non-zero)
    int docDiscount;
    if (documentDiscountMinor > 0) {
      docDiscount = documentDiscountMinor;
    } else if (documentDiscountPercent > 0) {
      docDiscount = (subtotal * documentDiscountPercent / 100).round();
    } else {
      docDiscount = 0;
    }

    final taxable = subtotal - docDiscount;
    final tax = documentTaxPercent > 0
        ? (taxable * documentTaxPercent / 100).round()
        : 0;
    final total = taxable + tax;

    return DocumentTotals(
      subtotalMinor: subtotal,
      discountMinor: docDiscount,
      taxMinor: tax,
      totalMinor: total < 0 ? 0 : total,
    );
  }
}

class LineItemInput {
  const LineItemInput({
    required this.quantity,
    required this.unitPriceMinor,
    this.discountPercent = 0.0,
    this.taxRate = 0.0,
  });

  final double quantity;
  final int unitPriceMinor;
  final double discountPercent;
  final double taxRate;

  /// Compute line total: (qty * unitPrice) - itemDiscount + itemTax
  int get lineTotal {
    final gross = (quantity * unitPriceMinor).round();
    final itemDiscount = (gross * discountPercent / 100).round();
    final afterDiscount = gross - itemDiscount;
    final itemTax = (afterDiscount * taxRate / 100).round();
    return afterDiscount + itemTax;
  }
}

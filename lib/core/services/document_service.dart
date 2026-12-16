// lib/core/services/document_service.dart
import 'package:drift/drift.dart';
import '../database/app_database.dart';

class DocumentService {
  static Future<String> nextInvoiceNumber(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) {
      final count = (await db.select(db.invoices).get()).length + 1;
      return 'INV-${count.toString().padLeft(3, '0')}';
    }
    final p = profiles.first;
    final num = p.nextInvoiceNumber;
    await (db.update(db.businessProfiles)..where((t) => t.id.equals(p.id)))
        .write(BusinessProfilesCompanion(nextInvoiceNumber: Value(num + 1)));
    return '${p.invoicePrefix}${num.toString().padLeft(3, '0')}';
  }

  static Future<String> nextQuotationNumber(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) {
      final count = (await db.select(db.quotations).get()).length + 1;
      return 'QUO-${count.toString().padLeft(3, '0')}';
    }
    final p = profiles.first;
    final num = p.nextQuotationNumber;
    await (db.update(db.businessProfiles)..where((t) => t.id.equals(p.id)))
        .write(BusinessProfilesCompanion(nextQuotationNumber: Value(num + 1)));
    return '${p.quotationPrefix}${num.toString().padLeft(3, '0')}';
  }

  /// Duplicates an existing invoice as a fresh draft with zero payments.
  static Future<int> duplicateInvoice(
    AppDatabase db,
    Invoice source,
    List<InvoiceItem> items,
  ) async {
    return db.transaction(() async {
      final newNumber = await nextInvoiceNumber(db);
      final now = DateTime.now();
      final newId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              invoiceNumber: newNumber,
              customerId: Value(source.customerId),
              customerSnapshot: Value(source.customerSnapshot),
              issueDate: now,
              dueDate: now.add(const Duration(days: 30)),
              currencyCode: Value(source.currencyCode),
              currencySymbol: Value(source.currencySymbol),
              subtotalMinor: Value(source.subtotalMinor),
              discountMinor: Value(source.discountMinor),
              discountPercent: Value(source.discountPercent),
              taxMinor: Value(source.taxMinor),
              taxPercent: Value(source.taxPercent),
              totalMinor: Value(source.totalMinor),
              amountPaidMinor: const Value(0),
              status: const Value('draft'),
              paymentTerms: Value(source.paymentTerms),
              notes: Value(source.notes),
              instructions: Value(source.instructions),
              signaturePath: Value(source.signaturePath),
            ),
          );

      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        await db.into(db.invoiceItems).insert(
              InvoiceItemsCompanion.insert(
                invoiceId: newId,
                sortOrder: Value(i),
                productId: Value(item.productId),
                description: item.description,
                unitType: Value(item.unitType),
                quantity: Value(item.quantity),
                unitPriceMinor: Value(item.unitPriceMinor),
                taxRate: Value(item.taxRate),
                discountPercent: Value(item.discountPercent),
                lineTotalMinor: Value(item.lineTotalMinor),
              ),
            );
      }
      return newId;
    });
  }

  /// Duplicates an existing quotation as a fresh draft.
  static Future<int> duplicateQuotation(
    AppDatabase db,
    Quotation source,
    List<QuotationItem> items,
  ) async {
    return db.transaction(() async {
      final newNumber = await nextQuotationNumber(db);
      final now = DateTime.now();
      final newId = await db.into(db.quotations).insert(
            QuotationsCompanion.insert(
              quotationNumber: newNumber,
              customerId: Value(source.customerId),
              customerSnapshot: Value(source.customerSnapshot),
              issueDate: now,
              validUntil: now.add(const Duration(days: 30)),
              currencyCode: Value(source.currencyCode),
              currencySymbol: Value(source.currencySymbol),
              subtotalMinor: Value(source.subtotalMinor),
              discountMinor: Value(source.discountMinor),
              discountPercent: Value(source.discountPercent),
              taxMinor: Value(source.taxMinor),
              taxPercent: Value(source.taxPercent),
              totalMinor: Value(source.totalMinor),
              status: const Value('draft'),
              notes: Value(source.notes),
              terms: Value(source.terms),
              signaturePath: Value(source.signaturePath),
            ),
          );

      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        await db.into(db.quotationItems).insert(
              QuotationItemsCompanion.insert(
                quotationId: newId,
                sortOrder: Value(i),
                productId: Value(item.productId),
                description: item.description,
                unitType: Value(item.unitType),
                quantity: Value(item.quantity),
                unitPriceMinor: Value(item.unitPriceMinor),
                taxRate: Value(item.taxRate),
                discountPercent: Value(item.discountPercent),
                lineTotalMinor: Value(item.lineTotalMinor),
              ),
            );
      }
      return newId;
    });
  }

  /// Atomically converts [quotation] into a new Invoice while preserving the quotation
  /// and guarding against duplicate conversions.
  static Future<int> convertQuotationToInvoice(
    AppDatabase db,
    Quotation quotation,
    List<QuotationItem> items,
  ) async {
    return db.transaction(() async {
      final fresh = await (db.select(db.quotations)
            ..where((t) => t.id.equals(quotation.id)))
          .getSingle();
      if (fresh.isConverted) {
        throw StateError('This quotation has already been converted.');
      }

      final invNumber = await nextInvoiceNumber(db);
      final now = DateTime.now();
      final invoiceId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              invoiceNumber: invNumber,
              customerId: Value(fresh.customerId),
              customerSnapshot: Value(fresh.customerSnapshot),
              issueDate: now,
              dueDate: now.add(const Duration(days: 30)),
              currencyCode: Value(fresh.currencyCode),
              currencySymbol: Value(fresh.currencySymbol),
              subtotalMinor: Value(fresh.subtotalMinor),
              discountMinor: Value(fresh.discountMinor),
              discountPercent: Value(fresh.discountPercent),
              taxMinor: Value(fresh.taxMinor),
              taxPercent: Value(fresh.taxPercent),
              totalMinor: Value(fresh.totalMinor),
              notes: Value(fresh.notes),
              paymentTerms: Value(fresh.terms ?? 'Net 30'),
              signaturePath: Value(fresh.signaturePath),
              status: const Value('unpaid'),
              sourceQuotationId: Value(fresh.id),
            ),
          );

      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        await db.into(db.invoiceItems).insert(
              InvoiceItemsCompanion.insert(
                invoiceId: invoiceId,
                sortOrder: Value(i),
                productId: Value(item.productId),
                description: item.description,
                unitType: Value(item.unitType),
                quantity: Value(item.quantity),
                unitPriceMinor: Value(item.unitPriceMinor),
                taxRate: Value(item.taxRate),
                discountPercent: Value(item.discountPercent),
                lineTotalMinor: Value(item.lineTotalMinor),
              ),
            );
      }

      await (db.update(db.quotations)..where((t) => t.id.equals(fresh.id)))
          .write(QuotationsCompanion(
        isConverted: const Value(true),
        convertedInvoiceId: Value(invoiceId),
        status: const Value('converted'),
        updatedAt: Value(DateTime.now()),
      ));

      return invoiceId;
    });
  }
}

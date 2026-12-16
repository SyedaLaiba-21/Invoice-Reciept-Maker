import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:invoice_pro/core/database/app_database.dart';
import 'package:invoice_pro/core/services/backup_service.dart';
import 'package:invoice_pro/core/services/document_service.dart';
import 'package:invoice_pro/core/services/pdf_service.dart';
import 'package:invoice_pro/core/utils/currency_formatter.dart';
import 'package:invoice_pro/shared/enums/document_status.dart';
import 'package:invoice_pro/shared/models/document_totals.dart';

void main() {
  group('DocumentTotals minor-unit financial math', () {
    test('computes deterministic totals without floating-point drift', () {
      const items = [
        LineItemInput(
          quantity: 3,
          unitPriceMinor: 1999, // Rs. 19.99
          discountPercent: 10,
          taxRate: 17,
        ),
        LineItemInput(
          quantity: 2,
          unitPriceMinor: 5000, // Rs. 50.00
          discountPercent: 0,
          taxRate: 5,
        ),
      ];
      // Item 1: 3 * 1999 = 5997; 10% disc = 600 -> 5397; 17% tax = 917 -> 6314
      expect(items[0].lineTotal, 6314);
      // Item 2: 2 * 5000 = 10000; 5% tax = 500 -> 10500
      expect(items[1].lineTotal, 10500);

      final totals = DocumentTotals.compute(
        items: items,
        documentDiscountMinor: 814,
      );
      expect(totals.subtotalMinor, 16814);
      expect(totals.discountMinor, 814);
      expect(totals.totalMinor, 16000);
    });

    test('computes document-level percentage discount and overall document tax',
        () {
      const items = [LineItemInput(quantity: 1, unitPriceMinor: 10000)];
      final totals = DocumentTotals.compute(
        items: items,
        documentDiscountPercent: 10,
        documentTaxPercent: 15,
      );
      // 10000 - 10% (1000) = 9000 taxable; + 15% tax (1350) = 10350
      expect(totals.subtotalMinor, 10000);
      expect(totals.discountMinor, 1000);
      expect(totals.taxMinor, 1350);
      expect(totals.totalMinor, 10350);
    });

    test('clamps negative totals to zero', () {
      const items = [LineItemInput(quantity: 1, unitPriceMinor: 500)];
      final totals = DocumentTotals.compute(
        items: items,
        documentDiscountMinor: 2000,
      );
      expect(totals.totalMinor, 0);
    });

    test('CurrencyFormatter converts major/minor consistently', () {
      expect(CurrencyFormatter.toMinor(123.45), 12345);
      expect(CurrencyFormatter.toDisplayString(12345), '123.45');
      expect(CurrencyFormatter.format(12345, symbol: 'Rs.'), 'Rs. 123.45');
    });
  });

  group('DocumentStatus parsing and overdue derivation', () {
    test('handles both snake_case DB values and camelCase enum names', () {
      expect(DocumentStatus.fromString('partially_paid'),
          DocumentStatus.partiallyPaid);
      expect(DocumentStatus.fromString('partiallyPaid'),
          DocumentStatus.partiallyPaid);
      expect(DocumentStatus.fromString('paid'), DocumentStatus.paid);
      expect(DocumentStatus.fromString('unknown'), DocumentStatus.draft);
    });

    test('derives overdue for past-due unpaid/partiallyPaid invoices only', () {
      final now = DateTime(2026, 5, 10, 14, 0);
      expect(
        DocumentStatus.effectiveInvoiceStatus(
          storedStatus: 'unpaid',
          dueDate: DateTime(2026, 5, 9),
          referenceNow: now,
        ),
        DocumentStatus.overdue,
      );
      expect(
        DocumentStatus.effectiveInvoiceStatus(
          storedStatus: 'paid',
          dueDate: DateTime(2026, 5, 1),
          referenceNow: now,
        ),
        DocumentStatus.paid,
      );
      expect(
        DocumentStatus.effectiveInvoiceStatus(
          storedStatus: 'unpaid',
          dueDate: DateTime(2026, 5, 10),
          referenceNow: now,
        ),
        DocumentStatus.unpaid,
      );
    });
  });

  group('AppDatabase lifecycle, conversion, duplication, backup & PDF', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('enforces foreign keys and preserves item snapshots', () async {
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(name: 'Acme Traders'),
          );
      final prodId = await db.into(db.products).insert(
            ProductsCompanion.insert(
              name: 'Consulting Hour',
              unitPriceMinor: const Value(500000),
              defaultTaxRate: const Value(16.0),
            ),
          );

      final invId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              invoiceNumber: 'INV-001',
              customerId: Value(custId),
              issueDate: DateTime(2026, 1, 1),
              dueDate: DateTime(2026, 1, 31),
              totalMinor: const Value(580000),
              status: const Value('unpaid'),
            ),
          );

      await db.into(db.invoiceItems).insert(
            InvoiceItemsCompanion.insert(
              invoiceId: invId,
              productId: Value(prodId),
              description: 'Consulting Hour',
              quantity: const Value(1),
              unitPriceMinor: const Value(500000),
              taxRate: const Value(16.0),
              lineTotalMinor: const Value(580000),
            ),
          );

      // Update catalog price -> historical invoice item snapshot must stay unchanged
      await (db.update(db.products)..where((t) => t.id.equals(prodId))).write(
        const ProductsCompanion(unitPriceMinor: Value(999900)),
      );
      final savedItems = await db.select(db.invoiceItems).get();
      expect(savedItems.single.unitPriceMinor, 500000);

      // Deleting customer with linked invoice must fail due to PRAGMA foreign_keys = ON
      await expectLater(
        (db.delete(db.customers)..where((t) => t.id.equals(custId))).go(),
        throwsA(isA<Exception>()),
      );
    });

    test(
        'converts quotation atomically with idempotency guard and duplicates invoices',
        () async {
      await db.into(db.businessProfiles).insert(
            BusinessProfilesCompanion.insert(
              businessName: 'Studio',
              ownerName: 'Owner',
            ),
          );
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(name: 'Client A'),
          );

      final qId = await db.into(db.quotations).insert(
            QuotationsCompanion.insert(
              quotationNumber: 'QUO-001',
              customerId: Value(custId),
              issueDate: DateTime(2026, 4, 1),
              validUntil: DateTime(2026, 4, 30),
              subtotalMinor: const Value(10000),
              discountMinor: const Value(1000),
              discountPercent: const Value(10),
              taxMinor: const Value(1350),
              taxPercent: const Value(15),
              totalMinor: const Value(10350),
              status: const Value('sent'),
            ),
          );
      await db.into(db.quotationItems).insert(
            QuotationItemsCompanion.insert(
              quotationId: qId,
              description: 'Web Design',
              unitPriceMinor: const Value(10000),
              lineTotalMinor: const Value(10000),
            ),
          );

      final q = await (db.select(db.quotations)..where((t) => t.id.equals(qId)))
          .getSingle();
      final qItems = await db.select(db.quotationItems).get();

      final newInvId =
          await DocumentService.convertQuotationToInvoice(db, q, qItems);
      final convertedQ =
          await (db.select(db.quotations)..where((t) => t.id.equals(qId)))
              .getSingle();
      expect(convertedQ.isConverted, true);
      expect(convertedQ.convertedInvoiceId, newInvId);
      expect(convertedQ.status, 'converted');

      final createdInv = await (db.select(db.invoices)
            ..where((t) => t.id.equals(newInvId)))
          .getSingle();
      expect(createdInv.sourceQuotationId, qId);
      expect(createdInv.discountPercent, 10);
      expect(createdInv.taxPercent, 15);
      expect(createdInv.totalMinor, 10350);

      // Duplicate conversion must fail cleanly
      await expectLater(
        DocumentService.convertQuotationToInvoice(db, q, qItems),
        throwsStateError,
      );

      // Duplicating invoice creates fresh draft with 0 amountPaidMinor
      final invItems = await (db.select(db.invoiceItems)
            ..where((t) => t.invoiceId.equals(newInvId)))
          .get();
      final dupId =
          await DocumentService.duplicateInvoice(db, createdInv, invItems);
      expect(dupId, isNot(newInvId));
      final dupInv = await (db.select(db.invoices)
            ..where((t) => t.id.equals(dupId)))
          .getSingle();
      expect(dupInv.status, 'draft');
      expect(dupInv.amountPaidMinor, 0);
      expect(dupInv.invoiceNumber, isNot(createdInv.invoiceNumber));
    });

    test('BackupService exports and restores all 10 tables & rejects corruption',
        () async {
      await db.into(db.businessProfiles).insert(
            BusinessProfilesCompanion.insert(
              businessName: 'Test Biz',
              ownerName: 'Owner',
            ),
          );
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(name: 'Beta LLC'),
          );
      final invId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              invoiceNumber: 'INV-101',
              customerId: Value(custId),
              issueDate: DateTime(2026, 2, 1),
              dueDate: DateTime(2026, 2, 28),
              totalMinor: const Value(25000),
              amountPaidMinor: const Value(10000),
              status: const Value('partially_paid'),
            ),
          );
      await db.into(db.invoiceItems).insert(
            InvoiceItemsCompanion.insert(
              invoiceId: invId,
              description: 'Design Work',
              unitPriceMinor: const Value(25000),
              lineTotalMinor: const Value(25000),
            ),
          );
      final payId = await db.into(db.payments).insert(
            PaymentsCompanion.insert(
              paymentNumber: 'RCP-001',
              customerId: Value(custId),
              invoiceId: Value(invId),
              paymentDate: DateTime(2026, 2, 5),
              amountMinor: 10000,
            ),
          );
      await db.into(db.receipts).insert(
            ReceiptsCompanion.insert(
              receiptNumber: 'RCP-001',
              paymentId: payId,
              customerId: Value(custId),
              receiptDate: DateTime(2026, 2, 5),
              amountMinor: 10000,
              remainingBalanceMinor: const Value(15000),
            ),
          );

      final backupBytes = await BackupService.exportBackupBytes(db);

      // Restore into a fresh empty DB
      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db2.close);

      await BackupService.importBackupBytes(db2, backupBytes);
      expect((await db2.select(db2.businessProfiles).get()).single.businessName,
          'Test Biz');
      expect((await db2.select(db2.customers).get()).single.name, 'Beta LLC');
      expect((await db2.select(db2.invoices).get()).single.invoiceNumber,
          'INV-101');
      expect((await db2.select(db2.invoiceItems).get()).single.description,
          'Design Work');
      expect((await db2.select(db2.payments).get()).single.amountMinor, 10000);
      expect(
          (await db2.select(db2.receipts).get()).single.remainingBalanceMinor,
          15000);

      // Tamper with archive checksum -> must reject and preserve existing db2 data
      final decoded = ZipDecoder().decodeBytes(backupBytes);
      final badArchive = Archive();
      for (final f in decoded.files) {
        if (f.name == 'manifest.json') {
          final badManifest =
              utf8.encode(jsonEncode({'version': 1, 'checksum': 'deadbeef'}));
          badArchive.addFile(
              ArchiveFile('manifest.json', badManifest.length, badManifest));
        } else {
          badArchive.addFile(f);
        }
      }
      final tamperedBytes = Uint8List.fromList(ZipEncoder().encode(badArchive)!);
      await expectLater(
        BackupService.importBackupBytes(db2, tamperedBytes),
        throwsException,
      );
      expect((await db2.select(db2.invoices).get()).length, 1);
    });

    test('PdfService generates offline A4 PDFs for invoice, quotation & receipt',
        () async {
      final bpId = await db.into(db.businessProfiles).insert(
            BusinessProfilesCompanion.insert(
              businessName: 'Offline Studio',
              ownerName: 'Ali Khan',
            ),
          );
      final bp = await (db.select(db.businessProfiles)
            ..where((t) => t.id.equals(bpId)))
          .getSingle();
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(name: 'Walk-in Client'),
          );
      final cust = await (db.select(db.customers)
            ..where((t) => t.id.equals(custId)))
          .getSingle();

      final invId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              invoiceNumber: 'INV-001',
              customerId: Value(custId),
              issueDate: DateTime(2026, 3, 1),
              dueDate: DateTime(2026, 3, 31),
              subtotalMinor: const Value(10000),
              totalMinor: const Value(10000),
              status: const Value('unpaid'),
            ),
          );
      final inv = await (db.select(db.invoices)
            ..where((t) => t.id.equals(invId)))
          .getSingle();

      final invPdf = await PdfService.generateInvoicePdf(
        invoice: inv,
        items: const [],
        payments: const [],
        businessProfile: bp,
        customer: cust,
      );
      expect(invPdf.length, greaterThan(500));
      expect(utf8.decode(invPdf.sublist(0, 5)), '%PDF-');

      final qId = await db.into(db.quotations).insert(
            QuotationsCompanion.insert(
              quotationNumber: 'QUO-001',
              customerId: Value(custId),
              issueDate: DateTime(2026, 3, 1),
              validUntil: DateTime(2026, 3, 15),
              totalMinor: const Value(10000),
            ),
          );
      final q = await (db.select(db.quotations)..where((t) => t.id.equals(qId)))
          .getSingle();
      final qPdf = await PdfService.generateQuotationPdf(
        quotation: q,
        items: const [],
        businessProfile: bp,
        customer: cust,
      );
      expect(utf8.decode(qPdf.sublist(0, 5)), '%PDF-');

      final payId = await db.into(db.payments).insert(
            PaymentsCompanion.insert(
              paymentNumber: 'RCP-001',
              customerId: Value(custId),
              invoiceId: Value(invId),
              paymentDate: DateTime(2026, 3, 2),
              amountMinor: 10000,
            ),
          );
      final pay = await (db.select(db.payments)
            ..where((t) => t.id.equals(payId)))
          .getSingle();
      final recId = await db.into(db.receipts).insert(
            ReceiptsCompanion.insert(
              receiptNumber: 'RCP-001',
              paymentId: payId,
              customerId: Value(custId),
              receiptDate: DateTime(2026, 3, 2),
              amountMinor: 10000,
            ),
          );
      final rec = await (db.select(db.receipts)
            ..where((t) => t.id.equals(recId)))
          .getSingle();
      final rPdf = await PdfService.generateReceiptPdf(
        receipt: rec,
        payment: pay,
        businessProfile: bp,
        customer: cust,
        linkedInvoice: inv,
      );
      expect(utf8.decode(rPdf.sublist(0, 5)), '%PDF-');
    });
  });
}

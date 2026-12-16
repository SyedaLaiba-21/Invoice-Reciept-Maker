// lib/core/services/pdf_service.dart
// On-demand A4 PDF generation for Invoices, Quotations, and Receipts.
// 100% offline: uses built-in PDF Type1 fonts (Helvetica) with zero network calls.
// Never caches multi-page byte arrays in memory — generates fresh on each call.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/currency_formatter.dart';

class PdfService {
  // ─── Palette (PDF colour space) ───────────────────────────────────────────
  static const _inkBlack = PdfColor.fromInt(0xFF0D1B2A);
  static const _prussianBlue = PdfColor.fromInt(0xFF1B263B);
  static const _duskBlue = PdfColor.fromInt(0xFF415A77);
  static const _dustyDenim = PdfColor.fromInt(0xFF778DA9);
  static const _alabaster = PdfColor.fromInt(0xFFE0E1DD);
  static const _success = PdfColor.fromInt(0xFF2E7D32);
  static const _warning = PdfColor.fromInt(0xFFF57C00);
  static const _white = PdfColors.white;

  // ─── INVOICE PDF ─────────────────────────────────────────────────────────
  static Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    required List<InvoiceItem> items,
    required List<Payment> payments,
    required BusinessProfile? businessProfile,
    Customer? customer,
  }) async {
    final doc = pw.Document(
      title: invoice.invoiceNumber,
      author: businessProfile?.businessName ?? 'InvoicePro',
    );

    // Load logo if available
    pw.MemoryImage? logoImage;
    if (businessProfile?.logoPath != null) {
      final f = File(businessProfile!.logoPath!);
      if (f.existsSync()) {
        logoImage = pw.MemoryImage(await f.readAsBytes());
      }
    }

    // Load signature if attached
    pw.MemoryImage? signatureImage;
    if (invoice.signaturePath != null) {
      final f = File(invoice.signaturePath!);
      if (f.existsSync()) {
        signatureImage = pw.MemoryImage(await f.readAsBytes());
      }
    }

    final font = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();
    final fontSemiBold = pw.Font.helveticaBold();

    final theme = pw.ThemeData.withFont(
      base: font,
      bold: fontBold,
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
    );

    final bp = businessProfile;
    final sym = invoice.currencySymbol;
    final df = DateFormat('dd MMM yyyy');

    // Split items into pages (max ~15 items per page for clean layout)
    const itemsPerPage = 15;
    final itemChunks = <List<InvoiceItem>>[];
    for (var i = 0; i < items.length; i += itemsPerPage) {
      itemChunks.add(items.sublist(
          i, i + itemsPerPage > items.length ? items.length : i + itemsPerPage));
    }
    if (itemChunks.isEmpty) itemChunks.add([]);

    for (var pageIndex = 0; pageIndex < itemChunks.length; pageIndex++) {
      final isLastPage = pageIndex == itemChunks.length - 1;
      final chunk = itemChunks[pageIndex];

      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────────
            _buildDocHeader(
              logoImage: logoImage,
              bp: bp,
              docType: 'INVOICE',
              docNumber: invoice.invoiceNumber,
              issueDate: df.format(invoice.issueDate),
              secondaryLabel: 'Due Date',
              secondaryDate: df.format(invoice.dueDate),
              status: invoice.status.toUpperCase(),
              sym: sym,
              fontBold: fontBold,
              fontSemiBold: fontSemiBold,
            ),
            pw.SizedBox(height: 14),
            // ── Bill To ─────────────────────────────────────────────────────
            if (customer != null || invoice.customerSnapshot != null)
              _buildBillTo(customer: customer, snapshot: invoice.customerSnapshot,
                  fontBold: fontBold, font: font),
            pw.SizedBox(height: 14),
            // ── Items table ─────────────────────────────────────────────────
            _buildItemsTable(
                items: chunk.map((i) => _LineItem(
                      description: i.description,
                      qty: i.quantity,
                      unit: i.unitType,
                      unitPrice: i.unitPriceMinor,
                      taxRate: i.taxRate,
                      discount: i.discountPercent,
                      lineTotal: i.lineTotalMinor,
                    )).toList(),
                sym: sym,
                fontBold: fontBold,
                continuedFromPrev: pageIndex > 0,
                continuesOnNext: !isLastPage),
            if (isLastPage) ...[
              pw.SizedBox(height: 10),
              _buildTotals(
                subtotal: invoice.subtotalMinor,
                discount: invoice.discountMinor,
                tax: invoice.taxMinor,
                total: invoice.totalMinor,
                amountPaid: invoice.amountPaidMinor,
                sym: sym,
                fontBold: fontBold,
              ),
              if (payments.isNotEmpty) ...[
                pw.SizedBox(height: 10),
                _buildPaymentsSection(payments: payments, sym: sym, fontBold: fontBold, df: df),
              ],
              if (invoice.paymentTerms != null ||
                  invoice.notes != null ||
                  invoice.instructions != null) ...[
                pw.SizedBox(height: 10),
                _buildNotes(
                  terms: invoice.paymentTerms,
                  notes: invoice.notes,
                  instructions: invoice.instructions,
                  font: font,
                ),
              ],
              if (signatureImage != null) ...[
                pw.SizedBox(height: 14),
                _buildSignatureBlock(signatureImage, fontSemiBold),
              ],
              pw.Spacer(),
              _buildFooter(bp, font),
            ],
          ],
        ),
      ));
    }

    return doc.save();
  }

  // ─── QUOTATION PDF ───────────────────────────────────────────────────────
  static Future<Uint8List> generateQuotationPdf({
    required Quotation quotation,
    required List<QuotationItem> items,
    required BusinessProfile? businessProfile,
    Customer? customer,
  }) async {
    final doc = pw.Document(
      title: quotation.quotationNumber,
      author: businessProfile?.businessName ?? 'InvoicePro',
    );

    pw.MemoryImage? logoImage;
    if (businessProfile?.logoPath != null) {
      final f = File(businessProfile!.logoPath!);
      if (f.existsSync()) {
        logoImage = pw.MemoryImage(await f.readAsBytes());
      }
    }

    pw.MemoryImage? signatureImage;
    if (quotation.signaturePath != null) {
      final f = File(quotation.signaturePath!);
      if (f.existsSync()) {
        signatureImage = pw.MemoryImage(await f.readAsBytes());
      }
    }

    final font = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();
    final fontSemiBold = pw.Font.helveticaBold();

    final theme = pw.ThemeData.withFont(
      base: font,
      bold: fontBold,
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
    );

    final bp = businessProfile;
    final sym = quotation.currencySymbol;
    final df = DateFormat('dd MMM yyyy');

    const itemsPerPage = 15;
    final itemChunks = <List<QuotationItem>>[];
    for (var i = 0; i < items.length; i += itemsPerPage) {
      itemChunks.add(items.sublist(
          i, i + itemsPerPage > items.length ? items.length : i + itemsPerPage));
    }
    if (itemChunks.isEmpty) itemChunks.add([]);

    for (var pageIndex = 0; pageIndex < itemChunks.length; pageIndex++) {
      final isLastPage = pageIndex == itemChunks.length - 1;
      final chunk = itemChunks[pageIndex];

      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _buildDocHeader(
              logoImage: logoImage,
              bp: bp,
              docType: 'QUOTATION',
              docNumber: quotation.quotationNumber,
              issueDate: df.format(quotation.issueDate),
              secondaryLabel: 'Valid Until',
              secondaryDate: df.format(quotation.validUntil),
              status: quotation.status.toUpperCase(),
              sym: sym,
              fontBold: fontBold,
              fontSemiBold: fontSemiBold,
            ),
            pw.SizedBox(height: 14),
            if (customer != null || quotation.customerSnapshot != null)
              _buildBillTo(customer: customer, snapshot: quotation.customerSnapshot,
                  fontBold: fontBold, font: font),
            pw.SizedBox(height: 14),
            _buildItemsTable(
                items: chunk.map((i) => _LineItem(
                      description: i.description,
                      qty: i.quantity,
                      unit: i.unitType,
                      unitPrice: i.unitPriceMinor,
                      taxRate: i.taxRate,
                      discount: i.discountPercent,
                      lineTotal: i.lineTotalMinor,
                    )).toList(),
                sym: sym,
                fontBold: fontBold,
                continuedFromPrev: pageIndex > 0,
                continuesOnNext: !isLastPage),
            if (isLastPage) ...[
              pw.SizedBox(height: 10),
              _buildTotals(
                subtotal: quotation.subtotalMinor,
                discount: quotation.discountMinor,
                tax: quotation.taxMinor,
                total: quotation.totalMinor,
                amountPaid: 0,
                sym: sym,
                fontBold: fontBold,
              ),
              if (quotation.notes != null || quotation.terms != null) ...[
                pw.SizedBox(height: 10),
                _buildNotes(
                  terms: quotation.terms,
                  notes: quotation.notes,
                  instructions: null,
                  font: font,
                ),
              ],
              if (signatureImage != null) ...[
                pw.SizedBox(height: 14),
                _buildSignatureBlock(signatureImage, fontSemiBold),
              ],
              pw.Spacer(),
              _buildFooter(bp, font),
            ],
          ],
        ),
      ));
    }

    return doc.save();
  }

  // ─── RECEIPT PDF ─────────────────────────────────────────────────────────
  static Future<Uint8List> generateReceiptPdf({
    required Receipt receipt,
    required Payment payment,
    required BusinessProfile? businessProfile,
    Customer? customer,
    Invoice? linkedInvoice,
  }) async {
    final doc = pw.Document(
      title: receipt.receiptNumber,
      author: businessProfile?.businessName ?? 'InvoicePro',
    );

    pw.MemoryImage? logoImage;
    if (businessProfile?.logoPath != null) {
      final f = File(businessProfile!.logoPath!);
      if (f.existsSync()) {
        logoImage = pw.MemoryImage(await f.readAsBytes());
      }
    }

    final font = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();
    final fontSemiBold = pw.Font.helveticaBold();

    final theme = pw.ThemeData.withFont(
      base: font,
      bold: fontBold,
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
    );

    final bp = businessProfile;
    final sym = linkedInvoice?.currencySymbol ?? 'Rs.';
    final df = DateFormat('dd MMM yyyy');

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Header
          _buildDocHeader(
            logoImage: logoImage,
            bp: bp,
            docType: 'PAYMENT RECEIPT',
            docNumber: receipt.receiptNumber,
            issueDate: df.format(receipt.receiptDate),
            secondaryLabel: 'Payment Date',
            secondaryDate: df.format(payment.paymentDate),
            status: 'PAID',
            sym: sym,
            fontBold: fontBold,
            fontSemiBold: fontSemiBold,
          ),
          pw.SizedBox(height: 20),
          // Paid To / From
          if (customer != null) ...[
            _buildBillTo(customer: customer, snapshot: null, fontBold: fontBold, font: font),
            pw.SizedBox(height: 14),
          ],
          // Receipt body
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _alabaster, width: 0.75),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Column(
              children: [
                _receiptRow('Receipt Number', receipt.receiptNumber, fontBold, fontSemiBold),
                _receiptDivider(),
                _receiptRow('Amount Paid',
                    CurrencyFormatter.format(receipt.amountMinor, symbol: sym),
                    fontBold, fontSemiBold, valueColor: _success, large: true),
                _receiptDivider(),
                _receiptRow('Payment Method', _methodLabel(payment.method), fontBold, fontSemiBold),
                if (payment.referenceNumber != null && payment.referenceNumber!.isNotEmpty) ...[
                  _receiptDivider(),
                  _receiptRow('Reference #', payment.referenceNumber!, fontBold, fontSemiBold),
                ],
                if (linkedInvoice != null) ...[
                  _receiptDivider(),
                  _receiptRow('Invoice #', linkedInvoice.invoiceNumber, fontBold, fontSemiBold),
                  _receiptDivider(),
                  _receiptRow('Invoice Total',
                      CurrencyFormatter.format(linkedInvoice.totalMinor, symbol: sym),
                      fontBold, fontSemiBold),
                  _receiptDivider(),
                  _receiptRow('Remaining Balance',
                      CurrencyFormatter.format(receipt.remainingBalanceMinor, symbol: sym),
                      fontBold, fontSemiBold,
                      valueColor: receipt.remainingBalanceMinor > 0 ? _warning : _success),
                ],
                if (payment.notes != null && payment.notes!.isNotEmpty) ...[
                  _receiptDivider(),
                  _receiptRow('Notes', payment.notes!, fontBold, fontSemiBold),
                ],
              ],
            ),
          ),
          pw.Spacer(),
          _buildFooter(bp, font),
        ],
      ),
    ));

    return doc.save();
  }

  // ─── Share / Print helpers ───────────────────────────────────────────────
  static Future<void> sharePdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], subject: filename);
  }

  static Future<void> printPdf({
    required Uint8List bytes,
    required String name,
  }) async {
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: name,
    );
  }

  // ─── Shared PDF building blocks ──────────────────────────────────────────

  static pw.Widget _buildDocHeader({
    required pw.MemoryImage? logoImage,
    required BusinessProfile? bp,
    required String docType,
    required String docNumber,
    required String issueDate,
    required String secondaryLabel,
    required String secondaryDate,
    required String status,
    required String sym,
    required pw.Font fontBold,
    required pw.Font fontSemiBold,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Business info (left)
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logoImage != null)
                pw.Image(logoImage, width: 72, height: 36, fit: pw.BoxFit.contain),
              if (logoImage != null) pw.SizedBox(height: 6),
              pw.Text(
                bp?.businessName ?? 'Your Business',
                style: pw.TextStyle(font: fontBold, fontSize: 14, color: _inkBlack),
              ),
              if (bp?.address != null)
                pw.Text(bp!.address!,
                    style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
              if (bp?.phone != null)
                pw.Text('Tel: ${bp!.phone!}',
                    style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
              if (bp?.email != null)
                pw.Text(bp!.email!,
                    style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
              if (bp?.taxRegNumber != null)
                pw.Text('Tax Reg: ${bp!.taxRegNumber!}',
                    style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
            ],
          ),
        ),
        // Doc metadata (right)
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(docType,
                style: pw.TextStyle(
                    font: fontBold, fontSize: 18, color: _prussianBlue)),
            pw.SizedBox(height: 4),
            pw.Text(docNumber,
                style: pw.TextStyle(
                    font: fontSemiBold, fontSize: 11, color: _duskBlue)),
            pw.SizedBox(height: 6),
            pw.Text('Issue Date: $issueDate',
                style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
            pw.Text('$secondaryLabel: $secondaryDate',
                style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: pw.BoxDecoration(
                color: status == 'PAID' ? _success : _duskBlue,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
              ),
              child: pw.Text(status,
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 8, color: _white)),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildBillTo({
    required Customer? customer,
    required String? snapshot,
    required pw.Font fontBold,
    required pw.Font font,
  }) {
    final lines = <String>[];
    if (customer != null) {
      lines.add(customer.name);
      if (customer.email != null) lines.add(customer.email!);
      if (customer.phone != null) lines.add(customer.phone!);
      if (customer.address != null) lines.add(customer.address!);
    } else if (snapshot != null && snapshot.isNotEmpty) {
      try {
        final m = jsonDecode(snapshot) as Map<String, dynamic>;
        final name = m['name'] as String?;
        if (name != null && name.isNotEmpty) lines.add(name);
        final phone = m['phone'] as String?;
        if (phone != null && phone.isNotEmpty) lines.add(phone);
        final email = m['email'] as String?;
        if (email != null && email.isNotEmpty) lines.add(email);
        final address = m['address'] as String?;
        if (address != null && address.isNotEmpty) lines.add(address);
      } catch (_) {
        lines.add(snapshot);
      }
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('BILL TO',
            style: pw.TextStyle(
                font: fontBold, fontSize: 7, color: _dustyDenim,
                letterSpacing: 1.0)),
        pw.SizedBox(height: 3),
        ...lines.asMap().entries.map((e) => pw.Text(
              e.value,
              style: pw.TextStyle(
                  font: e.key == 0 ? fontBold : font,
                  fontSize: e.key == 0 ? 11 : 9,
                  color: e.key == 0 ? _inkBlack : _dustyDenim),
            )),
      ],
    );
  }

  static pw.Widget _buildItemsTable({
    required List<_LineItem> items,
    required String sym,
    required pw.Font fontBold,
    required bool continuedFromPrev,
    required bool continuesOnNext,
  }) {
    final headers = ['#', 'Description', 'Qty', 'Unit Price', 'Tax%', 'Total'];
    final flexes = [1, 5, 2, 3, 2, 3];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (continuedFromPrev)
          pw.Text('(continued)',
              style: pw.TextStyle(fontSize: 8, color: _dustyDenim)),
        // Header row
        pw.Container(
          color: _prussianBlue,
          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: pw.Row(
            children: List.generate(headers.length, (i) => pw.Expanded(
              flex: flexes[i],
              child: pw.Text(headers[i],
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 8, color: _white),
                  textAlign: i > 1 ? pw.TextAlign.right : pw.TextAlign.left),
            )),
          ),
        ),
        // Data rows
        ...items.asMap().entries.map((e) {
          final idx = e.key;
          final item = e.value;
          final bg = idx.isEven ? _white : const PdfColor(0.95, 0.96, 0.95);
          return pw.Container(
            color: bg,
            padding:
                const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: pw.Row(children: [
              pw.Expanded(
                  flex: 1,
                  child: pw.Text('${idx + 1}',
                      style: pw.TextStyle(fontSize: 8, color: _dustyDenim))),
              pw.Expanded(
                  flex: 5,
                  child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(item.description,
                            style: pw.TextStyle(fontSize: 9, color: _inkBlack)),
                        pw.Text(item.unit,
                            style: pw.TextStyle(
                                fontSize: 7, color: _dustyDenim)),
                      ])),
              pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                      _formatQty(item.qty),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontSize: 9, color: _inkBlack))),
              pw.Expanded(
                  flex: 3,
                  child: pw.Text(
                      CurrencyFormatter.format(item.unitPrice, symbol: sym),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontSize: 9, color: _inkBlack))),
              pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                      '${item.taxRate.toStringAsFixed(1)}%',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontSize: 9, color: _inkBlack))),
              pw.Expanded(
                  flex: 3,
                  child: pw.Text(
                      CurrencyFormatter.format(item.lineTotal, symbol: sym),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                          font: fontBold, fontSize: 9, color: _inkBlack))),
            ]),
          );
        }),
        if (continuesOnNext)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text('Continues on next page...',
                style: pw.TextStyle(fontSize: 8, color: _dustyDenim)),
          ),
      ],
    );
  }

  static pw.Widget _buildTotals({
    required int subtotal,
    required int discount,
    required int tax,
    required int total,
    required int amountPaid,
    required String sym,
    required pw.Font fontBold,
  }) {
    final rows = <pw.Widget>[
      _totRow('Subtotal', CurrencyFormatter.format(subtotal, symbol: sym), fontBold, false),
    ];
    if (discount > 0) {
      rows.add(_totRow('Discount',
          '- ${CurrencyFormatter.format(discount, symbol: sym)}', fontBold, false,
          color: _success));
    }
    if (tax > 0) {
      rows.add(
          _totRow('Tax', CurrencyFormatter.format(tax, symbol: sym), fontBold, false));
    }
    rows.add(pw.Divider(color: _alabaster, thickness: 0.75));
    rows.add(
        _totRow('TOTAL', CurrencyFormatter.format(total, symbol: sym), fontBold, true));
    if (amountPaid > 0) {
      rows.add(_totRow('Amount Paid',
          CurrencyFormatter.format(amountPaid, symbol: sym), fontBold, false,
          color: _success));
      final remaining = total - amountPaid;
      rows.add(_totRow('Balance Due',
          CurrencyFormatter.format(remaining > 0 ? remaining : 0, symbol: sym),
          fontBold, false,
          color: remaining > 0 ? _warning : _success));
    }

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: 220,
        child: pw.Column(children: rows),
      ),
    );
  }

  static pw.Widget _totRow(
      String label, String value, pw.Font fontBold, bool large,
      {PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(
                  fontSize: large ? 10 : 9,
                  color: _dustyDenim,
                  font: large ? fontBold : null)),
          pw.Text(value,
              style: pw.TextStyle(
                  font: fontBold,
                  fontSize: large ? 12 : 9,
                  color: color ?? _inkBlack)),
        ],
      ),
    );
  }

  static pw.Widget _buildPaymentsSection({
    required List<Payment> payments,
    required String sym,
    required pw.Font fontBold,
    required DateFormat df,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('PAYMENT HISTORY',
            style: pw.TextStyle(
                font: fontBold, fontSize: 7, color: _dustyDenim,
                letterSpacing: 1.0)),
        pw.SizedBox(height: 4),
        ...payments.map((p) => pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                      '${df.format(p.paymentDate)} - ${_methodLabel(p.method)}',
                      style:
                          pw.TextStyle(fontSize: 8, color: _dustyDenim)),
                  pw.Text(
                      CurrencyFormatter.format(p.amountMinor, symbol: sym),
                      style: pw.TextStyle(
                          font: fontBold, fontSize: 8, color: _success)),
                ],
              ),
            )),
      ],
    );
  }

  static pw.Widget _buildNotes({
    required String? terms,
    required String? notes,
    required String? instructions,
    required pw.Font font,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (terms != null && terms.isNotEmpty) ...[
          pw.Text('Payment Terms',
              style: pw.TextStyle(fontSize: 7, color: _dustyDenim)),
          pw.SizedBox(height: 2),
          pw.Text(terms,
              style: pw.TextStyle(font: font, fontSize: 9, color: _inkBlack)),
          pw.SizedBox(height: 6),
        ],
        if (notes != null && notes.isNotEmpty) ...[
          pw.Text('Notes',
              style: pw.TextStyle(fontSize: 7, color: _dustyDenim)),
          pw.SizedBox(height: 2),
          pw.Text(notes,
              style: pw.TextStyle(font: font, fontSize: 9, color: _inkBlack)),
          pw.SizedBox(height: 6),
        ],
        if (instructions != null && instructions.isNotEmpty) ...[
          pw.Text('Instructions',
              style: pw.TextStyle(fontSize: 7, color: _dustyDenim)),
          pw.SizedBox(height: 2),
          pw.Text(instructions,
              style: pw.TextStyle(font: font, fontSize: 9, color: _inkBlack)),
        ],
      ],
    );
  }

  static pw.Widget _buildSignatureBlock(
      pw.MemoryImage signatureImage, pw.Font fontSemiBold) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Authorized Signature',
            style: pw.TextStyle(
                font: fontSemiBold, fontSize: 8, color: _dustyDenim)),
        pw.SizedBox(height: 4),
        pw.Image(signatureImage, width: 120, height: 48, fit: pw.BoxFit.contain),
        pw.Container(
            width: 140,
            height: 0.5,
            color: _dustyDenim),
      ],
    );
  }

  static pw.Widget _buildFooter(BusinessProfile? bp, pw.Font font) {
    return pw.Column(
      children: [
        pw.Divider(color: _alabaster, thickness: 0.5),
        pw.SizedBox(height: 4),
        pw.Text(
          bp != null
              ? '${bp.businessName} - Generated by InvoicePro'
              : 'Generated by InvoicePro',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(font: font, fontSize: 7, color: _dustyDenim),
        ),
      ],
    );
  }

  // ── Receipt-specific helpers ─────────────────────────────────────────────

  static pw.Widget _receiptRow(
      String label, String value, pw.Font fontBold, pw.Font fontSemiBold,
      {PdfColor? valueColor, bool large = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(fontSize: 9, color: _dustyDenim)),
          pw.Text(value,
              style: pw.TextStyle(
                  font: large ? fontBold : fontSemiBold,
                  fontSize: large ? 13 : 10,
                  color: valueColor ?? _inkBlack)),
        ],
      ),
    );
  }

  static pw.Widget _receiptDivider() =>
      pw.Divider(color: _alabaster, thickness: 0.5);

  // ── Misc helpers ─────────────────────────────────────────────────────────

  static String _formatQty(double qty) {
    if (qty == qty.truncate()) return qty.truncate().toString();
    return qty.toStringAsFixed(2);
  }

  static String _methodLabel(String method) {
    switch (method) {
      case 'bank_transfer': return 'Bank Transfer';
      case 'jazzcash': return 'JazzCash';
      case 'easypaisa': return 'Easypaisa';
      case 'cash': return 'Cash';
      default: return 'Other';
    }
  }
}

// ─── Internal DTO ────────────────────────────────────────────────────────────
class _LineItem {
  final String description;
  final double qty;
  final String unit;
  final int unitPrice;
  final double taxRate;
  final double discount;
  final int lineTotal;

  const _LineItem({
    required this.description,
    required this.qty,
    required this.unit,
    required this.unitPrice,
    required this.taxRate,
    required this.discount,
    required this.lineTotal,
  });
}

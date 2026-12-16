import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/pdf_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/pdf_preview_screen.dart';

class ReceiptDetailScreen extends ConsumerWidget {
  const ReceiptDetailScreen({super.key, required this.receiptId});
  final int receiptId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return FutureBuilder<Receipt?>(
      future: (db.select(db.receipts)..where((t) => t.id.equals(receiptId)))
          .getSingleOrNull(),
      builder: (ctx, snap) {
        if (!snap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final receipt = snap.data;
        if (receipt == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Receipt not found')));
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(receipt.receiptNumber),
            actions: [
              IconButton(
                icon: const Icon(Icons.picture_as_pdf_outlined),
                tooltip: 'Preview PDF',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PdfPreviewScreen(
                      title: receipt.receiptNumber,
                      filename: '${receipt.receiptNumber}.pdf',
                      buildPdf: () => _buildBytes(ref, receipt),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share PDF',
                onPressed: () => _sharePdf(context, ref, receipt),
              ),
              IconButton(
                icon: const Icon(Icons.print_outlined),
                tooltip: 'Print',
                onPressed: () => _printPdf(context, ref, receipt),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                      color: AppColors.success.withAlpha(30),
                      shape: BoxShape.circle),
                  child: const Icon(Icons.check,
                      color: AppColors.success, size: 32),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                  child: Text('Payment Received',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 18))),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  CurrencyFormatter.format(receipt.amountMinor),
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              _Row('Receipt No.', receipt.receiptNumber),
              _Row('Date', DateFormatter.display(receipt.receiptDate)),
              if (receipt.remainingBalanceMinor > 0)
                _Row('Remaining Balance',
                    CurrencyFormatter.format(receipt.remainingBalanceMinor),
                    valueColor: AppColors.warning),
              if (receipt.remainingBalanceMinor == 0)
                _Row('Balance', 'Fully Settled', valueColor: AppColors.success),
              if (receipt.notes != null) _Row('Notes', receipt.notes!),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  Future<Uint8List> _buildBytes(WidgetRef ref, Receipt receipt) async {
    final db = ref.read(databaseProvider);
    final payment = await (db.select(db.payments)
          ..where((t) => t.id.equals(receipt.paymentId)))
        .getSingle();
    final profiles = await db.select(db.businessProfiles).get();
    final bp = profiles.isNotEmpty ? profiles.first : null;
    Customer? customer;
    if (receipt.customerId != null) {
      customer = await (db.select(db.customers)
            ..where((t) => t.id.equals(receipt.customerId!)))
          .getSingleOrNull();
    }
    Invoice? invoice;
    if (payment.invoiceId != null) {
      invoice = await (db.select(db.invoices)
            ..where((t) => t.id.equals(payment.invoiceId!)))
          .getSingleOrNull();
    }
    return PdfService.generateReceiptPdf(
      receipt: receipt,
      payment: payment,
      businessProfile: bp,
      customer: customer,
      linkedInvoice: invoice,
    );
  }

  Future<void> _sharePdf(
      BuildContext context, WidgetRef ref, Receipt receipt) async {
    try {
      final bytes = await _buildBytes(ref, receipt);
      await PdfService.sharePdf(
          bytes: bytes, filename: '${receipt.receiptNumber}.pdf');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error generating PDF: $e'),
            backgroundColor: AppColors.error));
      }
    }
  }

  Future<void> _printPdf(
      BuildContext context, WidgetRef ref, Receipt receipt) async {
    try {
      final bytes = await _buildBytes(ref, receipt);
      await PdfService.printPdf(bytes: bytes, name: receipt.receiptNumber);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error printing PDF: $e'),
            backgroundColor: AppColors.error));
      }
    }
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label,
            style: TextStyle(color: AppColors.muted(context), fontSize: 13)),
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 13, color: valueColor)),
      ]),
    );
  }
}

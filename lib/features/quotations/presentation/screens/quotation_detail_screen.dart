import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/document_service.dart';
import '../../../../core/services/pdf_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/pdf_preview_screen.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/enums/document_status.dart';

class QuotationDetailScreen extends ConsumerWidget {
  const QuotationDetailScreen({super.key, required this.quotationId});
  final int quotationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return StreamBuilder<Quotation?>(
      stream: (db.select(db.quotations)
            ..where((t) => t.id.equals(quotationId)))
          .watchSingleOrNull(),
      builder: (ctx, qSnap) {
        if (qSnap.connectionState == ConnectionState.waiting && !qSnap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final q = qSnap.data;
        if (q == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Quotation not found')));
        }
        return StreamBuilder<List<QuotationItem>>(
          stream: (db.select(db.quotationItems)
                ..where((t) => t.quotationId.equals(quotationId))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .watch(),
          builder: (ctx, itemsSnap) {
            final items = itemsSnap.data ?? const <QuotationItem>[];
            final status = DocumentStatus.fromString(q.status);

            Future<Uint8List> buildBytes() =>
                _buildQuotationPdfBytes(ref, q, items);

            return Scaffold(
              appBar: AppBar(
                title: Text(q.quotationNumber),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    tooltip: 'Preview PDF',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PdfPreviewScreen(
                          title: q.quotationNumber,
                          filename: '${q.quotationNumber}.pdf',
                          buildPdf: buildBytes,
                        ),
                      ),
                    ),
                  ),
                  if (!q.isConverted)
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => context
                            .go('/documents/quotations/$quotationId/edit')),
                  PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'convert') {
                        final ok = await showConfirmDialog(context,
                            title: 'Convert to Invoice',
                            message:
                                'Convert ${q.quotationNumber} to an Invoice? The quotation will be preserved.',
                            confirmLabel: 'Convert');
                        if (ok && context.mounted) {
                          await _convert(context, db, q, items);
                        }
                      } else if (action == 'duplicate') {
                        final newId =
                            await DocumentService.duplicateQuotation(
                                db, q, items);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Quotation duplicated')),
                          );
                          context.go('/documents/quotations/$newId');
                        }
                      } else if (action == 'status_sent' ||
                          action == 'status_accepted' ||
                          action == 'status_rejected') {
                        final newStatus = action.replaceFirst('status_', '');
                        await (db.update(db.quotations)
                              ..where((t) => t.id.equals(q.id)))
                            .write(QuotationsCompanion(
                          status: Value(newStatus),
                          updatedAt: Value(DateTime.now()),
                        ));
                      } else if (action == 'pdf_share') {
                        await _quotSharePdf(context, ref, q, items);
                      } else if (action == 'pdf_print') {
                        await _quotPrintPdf(context, ref, q, items);
                      } else if (action == 'delete') {
                        final ok = await showConfirmDialog(context,
                            title: 'Delete Quotation',
                            message: 'Delete ${q.quotationNumber}?',
                            isDestructive: true,
                            confirmLabel: 'Delete');
                        if (ok && context.mounted) {
                          await db.transaction(() async {
                            await (db.delete(db.quotationItems)
                                  ..where((t) =>
                                      t.quotationId.equals(quotationId)))
                                .go();
                            await (db.delete(db.quotations)
                                  ..where((t) => t.id.equals(quotationId)))
                                .go();
                          });
                          if (context.mounted) context.pop();
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      if (!q.isConverted)
                        const PopupMenuItem(
                            value: 'convert',
                            child: Text('Convert to Invoice')),
                      const PopupMenuItem(
                          value: 'duplicate',
                          child: Row(children: [
                            Icon(Icons.copy_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Duplicate'),
                          ])),
                      if (!q.isConverted) ...[
                        const PopupMenuItem(
                            value: 'status_sent', child: Text('Mark as Sent')),
                        const PopupMenuItem(
                            value: 'status_accepted',
                            child: Text('Mark as Accepted')),
                        const PopupMenuItem(
                            value: 'status_rejected',
                            child: Text('Mark as Rejected')),
                      ],
                      const PopupMenuItem(
                          value: 'pdf_share',
                          child: Row(children: [
                            Icon(Icons.share_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Share PDF'),
                          ])),
                      const PopupMenuItem(
                          value: 'pdf_print',
                          child: Row(children: [
                            Icon(Icons.print_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Print PDF'),
                          ])),
                      const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete',
                              style: TextStyle(color: AppColors.error))),
                    ],
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusBadge(status: status),
                        Text(DateFormatter.display(q.issueDate),
                            style: TextStyle(
                                color: AppColors.muted(context), fontSize: 13)),
                      ]),
                  const SizedBox(height: 10),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Valid Until:',
                            style: TextStyle(
                                color: AppColors.muted(context), fontSize: 13)),
                        Text(DateFormatter.display(q.validUntil),
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: q.validUntil.isBefore(DateTime.now()) &&
                                        !q.isConverted
                                    ? AppColors.overdue
                                    : null)),
                      ]),
                  if (q.isConverted)
                    GestureDetector(
                      onTap: q.convertedInvoiceId != null
                          ? () => context
                              .go('/documents/invoices/${q.convertedInvoiceId}')
                          : null,
                      child: Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: AppColors.success.withAlpha(20),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: AppColors.success.withAlpha(60))),
                          child: const Row(children: [
                            Icon(Icons.check_circle_outline,
                                color: AppColors.success, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text('Converted to Invoice (tap to view)',
                                  style: TextStyle(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13)),
                            ),
                            Icon(Icons.chevron_right,
                                color: AppColors.success, size: 18),
                          ])),
                    ),
                  const Divider(height: 24),
                  const Text('Items',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 10),
                  ...items.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(item.description,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500)),
                                    Text(
                                        '${item.quantity} × ${CurrencyFormatter.format(item.unitPriceMinor, symbol: q.currencySymbol)}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.muted(context))),
                                  ])),
                              Text(
                                  CurrencyFormatter.format(item.lineTotalMinor,
                                      symbol: q.currencySymbol),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ])),
                            ]),
                      )),
                  const Divider(height: 24),
                  _TR(
                      'Subtotal',
                      CurrencyFormatter.format(q.subtotalMinor,
                          symbol: q.currencySymbol)),
                  if (q.discountMinor > 0)
                    _TR(
                        'Discount',
                        '- ${CurrencyFormatter.format(q.discountMinor, symbol: q.currencySymbol)}'),
                  if (q.taxMinor > 0)
                    _TR(
                        'Tax',
                        CurrencyFormatter.format(q.taxMinor,
                            symbol: q.currencySymbol)),
                  const Divider(height: 16),
                  _TR(
                      'Total',
                      CurrencyFormatter.format(q.totalMinor,
                          symbol: q.currencySymbol),
                      bold: true),
                  if (q.notes != null) ...[
                    const SizedBox(height: 20),
                    Text('Notes',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.muted(context))),
                    const SizedBox(height: 4),
                    Text(q.notes!, style: const TextStyle(fontSize: 13)),
                  ],
                  if (!q.isConverted) ...[
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final ok = await showConfirmDialog(context,
                            title: 'Convert to Invoice',
                            message:
                                'Convert to Invoice? The quotation will be preserved.',
                            confirmLabel: 'Convert');
                        if (ok && context.mounted) {
                          await _convert(context, db, q, items);
                        }
                      },
                      icon: const Icon(Icons.transform, size: 18),
                      label: const Text('Convert to Invoice'),
                    ),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _convert(BuildContext context, AppDatabase db, Quotation q,
      List<QuotationItem> items) async {
    try {
      final newInvoiceId =
          await DocumentService.convertQuotationToInvoice(db, q, items);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Converted to invoice successfully!')));
        context.go('/documents/invoices/$newInvoiceId');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Conversion failed: $e'),
            backgroundColor: AppColors.error));
      }
    }
  }
}

class _TR extends StatelessWidget {
  const _TR(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: bold ? null : AppColors.muted(context))),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 15 : 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ]));
  }
}

Future<Uint8List> _buildQuotationPdfBytes(
  WidgetRef ref,
  Quotation q,
  List<QuotationItem> items,
) async {
  final db = ref.read(databaseProvider);
  final profiles = await db.select(db.businessProfiles).get();
  final bp = profiles.isNotEmpty ? profiles.first : null;
  Customer? customer;
  if (q.customerId != null) {
    customer = await (db.select(db.customers)
          ..where((t) => t.id.equals(q.customerId!)))
        .getSingleOrNull();
  }
  return PdfService.generateQuotationPdf(
    quotation: q,
    items: items,
    businessProfile: bp,
    customer: customer,
  );
}

Future<void> _quotSharePdf(
  BuildContext context,
  WidgetRef ref,
  Quotation q,
  List<QuotationItem> items,
) async {
  try {
    final bytes = await _buildQuotationPdfBytes(ref, q, items);
    await PdfService.sharePdf(
        bytes: bytes, filename: '${q.quotationNumber}.pdf');
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error generating PDF: $e'),
          backgroundColor: AppColors.error));
    }
  }
}

Future<void> _quotPrintPdf(
  BuildContext context,
  WidgetRef ref,
  Quotation q,
  List<QuotationItem> items,
) async {
  try {
    final bytes = await _buildQuotationPdfBytes(ref, q, items);
    await PdfService.printPdf(bytes: bytes, name: q.quotationNumber);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error printing PDF: $e'),
          backgroundColor: AppColors.error));
    }
  }
}

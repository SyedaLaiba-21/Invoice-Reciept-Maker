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
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/enums/document_status.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return StreamBuilder<Invoice?>(
      stream: (db.select(db.invoices)..where((t) => t.id.equals(invoiceId)))
          .watchSingleOrNull(),
      builder: (ctx, invSnap) {
        if (invSnap.connectionState == ConnectionState.waiting &&
            !invSnap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final invoice = invSnap.data;
        if (invoice == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Invoice not found')));
        }
        return StreamBuilder<List<InvoiceItem>>(
          stream: (db.select(db.invoiceItems)
                ..where((t) => t.invoiceId.equals(invoiceId))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .watch(),
          builder: (ctx, itemsSnap) {
            return StreamBuilder<List<Payment>>(
              stream: (db.select(db.payments)
                    ..where((t) => t.invoiceId.equals(invoiceId))
                    ..orderBy([(t) => OrderingTerm.desc(t.paymentDate)]))
                  .watch(),
              builder: (ctx, paySnap) {
                final items = itemsSnap.data ?? const <InvoiceItem>[];
                final payments = paySnap.data ?? const <Payment>[];
                final status = DocumentStatus.effectiveInvoiceStatus(
                  storedStatus: invoice.status,
                  dueDate: invoice.dueDate,
                );
                final remaining = invoice.totalMinor - invoice.amountPaidMinor;

                Future<Uint8List> buildBytes() =>
                    _buildInvoicePdfBytes(ref, invoice, items, payments);

                return Scaffold(
                  appBar: AppBar(
                    title: Text(invoice.invoiceNumber),
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        tooltip: 'Preview PDF',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PdfPreviewScreen(
                              title: invoice.invoiceNumber,
                              filename: '${invoice.invoiceNumber}.pdf',
                              buildPdf: buildBytes,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            context.go('/documents/invoices/$invoiceId/edit'),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'payment') {
                            context.go(
                                '/home/payments/new?invoiceId=$invoiceId');
                          } else if (action == 'duplicate') {
                            final newId =
                                await DocumentService.duplicateInvoice(
                                    db, invoice, items);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Invoice duplicated')),
                              );
                              context.go('/documents/invoices/$newId');
                            }
                          } else if (action == 'pdf_share') {
                            await _generateAndSharePdf(
                                context, ref, invoice, items, payments);
                          } else if (action == 'pdf_print') {
                            await _generateAndPrintPdf(
                                context, ref, invoice, items, payments);
                          } else if (action == 'delete') {
                            if (payments.isNotEmpty) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Cannot delete an invoice with recorded payments.'),
                                    backgroundColor: AppColors.warning,
                                  ),
                                );
                              }
                              return;
                            }
                            final ok = await showConfirmDialog(context,
                                title: 'Delete Invoice',
                                message:
                                    'Delete ${invoice.invoiceNumber}? This cannot be undone.',
                                isDestructive: true,
                                confirmLabel: 'Delete');
                            if (ok && context.mounted) {
                              await db.transaction(() async {
                                await (db.delete(db.invoiceItems)
                                      ..where(
                                          (t) => t.invoiceId.equals(invoiceId)))
                                    .go();
                                await (db.delete(db.invoices)
                                      ..where((t) => t.id.equals(invoiceId)))
                                    .go();
                              });
                              if (context.mounted) context.pop();
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: 'payment', child: Text('Record Payment')),
                          const PopupMenuItem(
                              value: 'duplicate',
                              child: Row(children: [
                                Icon(Icons.copy_outlined, size: 18),
                                SizedBox(width: 10),
                                Text('Duplicate'),
                              ])),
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
                            Text(DateFormatter.display(invoice.issueDate),
                                style: TextStyle(
                                    color: AppColors.muted(context), fontSize: 13)),
                          ]),
                      const SizedBox(height: 10),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Due Date:',
                                style: TextStyle(
                                    color: AppColors.muted(context), fontSize: 13)),
                            Text(
                              DateFormatter.display(invoice.dueDate),
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: status == DocumentStatus.overdue
                                      ? AppColors.overdue
                                      : null),
                            ),
                          ]),
                      const Divider(height: 24),
                      const Text('Items',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 10),
                      ...items.map((item) => _ItemRow(
                          item: item, symbol: invoice.currencySymbol)),
                      const Divider(height: 24),
                      _TotRow(
                          'Subtotal',
                          CurrencyFormatter.format(invoice.subtotalMinor,
                              symbol: invoice.currencySymbol)),
                      if (invoice.discountMinor > 0)
                        _TotRow(
                            'Discount',
                            '- ${CurrencyFormatter.format(invoice.discountMinor, symbol: invoice.currencySymbol)}',
                            color: AppColors.success),
                      if (invoice.taxMinor > 0)
                        _TotRow(
                            'Tax',
                            CurrencyFormatter.format(invoice.taxMinor,
                                symbol: invoice.currencySymbol)),
                      const Divider(height: 16),
                      _TotRow(
                          'Total',
                          CurrencyFormatter.format(invoice.totalMinor,
                              symbol: invoice.currencySymbol),
                          bold: true),
                      if (invoice.amountPaidMinor > 0)
                        _TotRow(
                            'Amount Paid',
                            CurrencyFormatter.format(invoice.amountPaidMinor,
                                symbol: invoice.currencySymbol),
                            color: AppColors.success),
                      if (remaining > 0)
                        _TotRow(
                            'Remaining',
                            CurrencyFormatter.format(remaining,
                                symbol: invoice.currencySymbol),
                            color: AppColors.warning,
                            bold: true),
                      if (payments.isNotEmpty) ...[
                        const SectionHeader(title: 'Payment History'),
                        ...payments.map((p) => ListTile(
                              dense: true,
                              leading: const Icon(Icons.payments_outlined,
                                  size: 18, color: AppColors.duskBlue),
                              title: Text(p.paymentNumber,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500)),
                              subtitle: Text(
                                  DateFormatter.display(p.paymentDate),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted(context))),
                              trailing: Text(
                                  CurrencyFormatter.format(p.amountMinor,
                                      symbol: invoice.currencySymbol),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: AppColors.success,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ])),
                            )),
                      ],
                      if (invoice.notes != null) ...[
                        const SizedBox(height: 20),
                        Text('Notes',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.muted(context))),
                        const SizedBox(height: 4),
                        Text(invoice.notes!,
                            style: const TextStyle(fontSize: 13)),
                      ],
                      const SizedBox(height: 20),
                      if (status != DocumentStatus.paid &&
                          status != DocumentStatus.cancelled)
                        ElevatedButton.icon(
                          onPressed: () => context
                              .go('/home/payments/new?invoiceId=$invoiceId'),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Record Payment'),
                        ),
                      const SizedBox(height: 40),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

Future<Uint8List> _buildInvoicePdfBytes(
  WidgetRef ref,
  Invoice invoice,
  List<InvoiceItem> items,
  List<Payment> payments,
) async {
  final db = ref.read(databaseProvider);
  final profiles = await db.select(db.businessProfiles).get();
  final bp = profiles.isNotEmpty ? profiles.first : null;
  Customer? customer;
  if (invoice.customerId != null) {
    customer = await (db.select(db.customers)
          ..where((t) => t.id.equals(invoice.customerId!)))
        .getSingleOrNull();
  }
  return PdfService.generateInvoicePdf(
    invoice: invoice,
    items: items,
    payments: payments,
    businessProfile: bp,
    customer: customer,
  );
}

Future<void> _generateAndSharePdf(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
  List<InvoiceItem> items,
  List<Payment> payments,
) async {
  try {
    final bytes = await _buildInvoicePdfBytes(ref, invoice, items, payments);
    await PdfService.sharePdf(
        bytes: bytes, filename: '${invoice.invoiceNumber}.pdf');
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error generating PDF: $e'),
          backgroundColor: AppColors.error));
    }
  }
}

Future<void> _generateAndPrintPdf(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
  List<InvoiceItem> items,
  List<Payment> payments,
) async {
  try {
    final bytes = await _buildInvoicePdfBytes(ref, invoice, items, payments);
    await PdfService.printPdf(bytes: bytes, name: invoice.invoiceNumber);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error printing PDF: $e'),
          backgroundColor: AppColors.error));
    }
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.symbol});
  final InvoiceItem item;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.description,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            Text(
                '${item.quantity} × ${CurrencyFormatter.format(item.unitPriceMinor, symbol: symbol)}',
                style:
                    TextStyle(fontSize: 11, color: AppColors.muted(context))),
          ]),
        ),
        Text(CurrencyFormatter.format(item.lineTotalMinor, symbol: symbol),
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }
}

class _TotRow extends StatelessWidget {
  const _TotRow(this.label, this.value, {this.bold = false, this.color});
  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: bold ? null : AppColors.muted(context))),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 15 : 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}

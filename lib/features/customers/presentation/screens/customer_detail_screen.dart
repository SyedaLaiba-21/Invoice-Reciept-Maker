import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/enums/document_status.dart';
import '../../../../core/widgets/status_badge.dart';

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return FutureBuilder(
      future: Future.wait([
        (db.select(db.customers)..where((t) => t.id.equals(customerId)))
            .getSingleOrNull(),
        (db.select(db.invoices)
              ..where((t) => t.customerId.equals(customerId))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get(),
        (db.select(db.quotations)
              ..where((t) => t.customerId.equals(customerId))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get(),
        (db.select(db.payments)
              ..where((t) => t.customerId.equals(customerId))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get(),
        (db.select(db.receipts)
              ..where((t) => t.customerId.equals(customerId))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get(),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final customer = snap.data![0] as Customer?;
        if (customer == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Customer not found')));
        }
        final invoices = snap.data![1] as List<Invoice>;
        final quotations = snap.data![2] as List<Quotation>;
        final payments = snap.data![3] as List<Payment>;
        final receipts = snap.data![4] as List<Receipt>;

        final hasLinkedRecords = invoices.isNotEmpty ||
            quotations.isNotEmpty ||
            payments.isNotEmpty ||
            receipts.isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: Text(customer.name),
            actions: [
              IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () =>
                      context.go('/home/customers/$customerId/edit')),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: hasLinkedRecords
                    ? () => _showDeletionBlockedDialog(
                          context,
                          customerName: customer.name,
                          invoiceCount: invoices.length,
                          quotationCount: quotations.length,
                          paymentCount: payments.length,
                          receiptCount: receipts.length,
                        )
                    : () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Delete Customer',
                          message:
                              'Delete ${customer.name}? This cannot be undone.',
                          isDestructive: true,
                          confirmLabel: 'Delete',
                        );
                        if (ok && context.mounted) {
                          await ref
                              .read(databaseProvider)
                              .delete(ref.read(databaseProvider).customers)
                              .delete(customer);
                          if (context.mounted) context.pop();
                        }
                      },
              ),
            ],
          ),
          body: ListView(
            children: [
              _InfoSection(customer: customer),
              SectionHeader(title: 'Invoices (${invoices.length})'),
              if (invoices.isEmpty)
                Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No invoices',
                        style: TextStyle(color: AppColors.muted(context))))
              else
                ...invoices.map((inv) => _InvoiceTile(invoice: inv)),
              SectionHeader(title: 'Quotations (${quotations.length})'),
              if (quotations.isEmpty)
                Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No quotations',
                        style: TextStyle(color: AppColors.muted(context))))
              else
                ...quotations.map((q) => _QuotationTile(quotation: q)),
              SectionHeader(title: 'Payments (${payments.length})'),
              if (payments.isEmpty)
                Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No payments',
                        style: TextStyle(color: AppColors.muted(context))))
              else
                ...payments.map((p) => _PaymentTile(payment: p)),
              SectionHeader(title: 'Receipts (${receipts.length})'),
              if (receipts.isEmpty)
                Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No receipts',
                        style: TextStyle(color: AppColors.muted(context))))
              else
                ...receipts.map((r) => _ReceiptTile(receipt: r)),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  void _showDeletionBlockedDialog(
    BuildContext context, {
    required String customerName,
    required int invoiceCount,
    required int quotationCount,
    required int paymentCount,
    required int receiptCount,
  }) {
    final parts = <String>[
      if (invoiceCount > 0) '$invoiceCount invoice(s)',
      if (quotationCount > 0) '$quotationCount quotation(s)',
      if (paymentCount > 0) '$paymentCount payment(s)',
      if (receiptCount > 0) '$receiptCount receipt(s)',
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cannot Delete Customer'),
        content: Text(
          '$customerName cannot be deleted because linked financial records exist: ${parts.join(', ')}.\n\nReview or remove those records below first to preserve audit integrity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.go('/documents');
            },
            child: const Text('View Documents'),
          ),
        ],
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.customer});
  final Customer customer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (customer.email != null)
            _Row(icon: Icons.email_outlined, text: customer.email!),
          if (customer.phone != null)
            _Row(icon: Icons.phone_outlined, text: customer.phone!),
          if (customer.address != null)
            _Row(icon: Icons.location_on_outlined, text: customer.address!),
          if (customer.taxRegNumber != null)
            _Row(
                icon: Icons.badge_outlined,
                text: 'Tax: ${customer.taxRegNumber!}'),
          if (customer.notes != null)
            _Row(icon: Icons.notes_outlined, text: customer.notes!),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.muted(context)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({required this.invoice});
  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.go('/documents/invoices/${invoice.id}'),
      title: Text(invoice.invoiceNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(DateFormatter.display(invoice.issueDate),
          style: TextStyle(fontSize: 11, color: AppColors.muted(context))),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
              CurrencyFormatter.format(invoice.totalMinor,
                  symbol: invoice.currencySymbol),
              style: AppTextStyles.moneySmall),
          StatusBadge(status: DocumentStatus.fromString(invoice.status)),
        ],
      ),
    );
  }
}

class _QuotationTile extends StatelessWidget {
  const _QuotationTile({required this.quotation});
  final Quotation quotation;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.go('/documents/quotations/${quotation.id}'),
      title: Text(quotation.quotationNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(DateFormatter.display(quotation.issueDate),
          style: TextStyle(fontSize: 11, color: AppColors.muted(context))),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
              CurrencyFormatter.format(quotation.totalMinor,
                  symbol: quotation.currencySymbol),
              style: AppTextStyles.moneySmall),
          StatusBadge(status: DocumentStatus.fromString(quotation.status)),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.payment});
  final Payment payment;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.payments_outlined,
          color: AppColors.duskBlue, size: 20),
      title: Text(payment.paymentNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(DateFormatter.display(payment.paymentDate),
          style: TextStyle(fontSize: 11, color: AppColors.muted(context))),
      trailing: Text(CurrencyFormatter.format(payment.amountMinor),
          style: AppTextStyles.moneySmall.copyWith(color: AppColors.success)),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({required this.receipt});
  final Receipt receipt;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.go('/home/receipts/${receipt.id}'),
      leading: const Icon(Icons.receipt_outlined,
          color: AppColors.success, size: 20),
      title: Text(receipt.receiptNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(DateFormatter.display(receipt.receiptDate),
          style: TextStyle(fontSize: 11, color: AppColors.muted(context))),
      trailing: Text(CurrencyFormatter.format(receipt.amountMinor),
          style: AppTextStyles.moneySmall.copyWith(color: AppColors.success)),
    );
  }
}

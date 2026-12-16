import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/enums/document_status.dart';
import '../../../../shared/enums/payment_method.dart';

// Reactive dashboard aggregates provider driven by SQLite table watches
final _dashInvoicesStream = StreamProvider<List<Invoice>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.invoices)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final _dashPaymentsStream = StreamProvider<List<Payment>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.payments)
        ..orderBy([(t) => OrderingTerm.desc(t.paymentDate)]))
      .watch();
});

final _dashProfilesStream = StreamProvider<List<BusinessProfile>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.businessProfiles).watch();
});

final dashboardProvider = Provider<AsyncValue<DashboardData>>((ref) {
  final invAsync = ref.watch(_dashInvoicesStream);
  final payAsync = ref.watch(_dashPaymentsStream);
  final profAsync = ref.watch(_dashProfilesStream);

  if (invAsync.hasError) {
    return AsyncValue.error(invAsync.error!, invAsync.stackTrace!);
  }
  if (payAsync.hasError) {
    return AsyncValue.error(payAsync.error!, payAsync.stackTrace!);
  }
  if (profAsync.hasError) {
    return AsyncValue.error(profAsync.error!, profAsync.stackTrace!);
  }
  if (!invAsync.hasValue || !payAsync.hasValue || !profAsync.hasValue) {
    return const AsyncValue.loading();
  }

  return AsyncValue.data(
    DashboardData.compute(
      invoices: invAsync.value!,
      payments: payAsync.value!,
      profiles: profAsync.value!,
    ),
  );
});

class DashboardData {
  final int totalInvoices;
  final int paidCount;
  final int unpaidCount;
  final int overdueCount;
  final int totalRevenueMinor;
  final int outstandingMinor;
  final int paidMinor;
  final int monthRevenueMinor;
  final List<Invoice> recentInvoices;
  final List<Payment> recentPayments;
  final BusinessProfile? businessProfile;

  const DashboardData({
    required this.totalInvoices,
    required this.paidCount,
    required this.unpaidCount,
    required this.overdueCount,
    required this.totalRevenueMinor,
    required this.outstandingMinor,
    required this.paidMinor,
    required this.monthRevenueMinor,
    required this.recentInvoices,
    required this.recentPayments,
    this.businessProfile,
  });

  factory DashboardData.compute({
    required List<Invoice> invoices,
    required List<Payment> payments,
    required List<BusinessProfile> profiles,
  }) {
    final now = DateTime.now();
    final monthStart = DateFormatter.startOfMonth(now);

    int paidCount = 0, unpaidCount = 0, overdueCount = 0;
    int totalRev = 0, outstanding = 0, paidAmt = 0, monthRev = 0;

    for (final inv in invoices) {
      final status = DocumentStatus.effectiveInvoiceStatus(
        storedStatus: inv.status,
        dueDate: inv.dueDate,
        referenceNow: now,
      );
      if (status == DocumentStatus.paid) {
        paidCount++;
        paidAmt += inv.amountPaidMinor;
        totalRev += inv.totalMinor;
      } else if (status == DocumentStatus.cancelled ||
          status == DocumentStatus.draft) {
        // excluded from receivables & active counts
      } else {
        unpaidCount++;
        final rem = inv.totalMinor - inv.amountPaidMinor;
        if (rem > 0) outstanding += rem;
        paidAmt += inv.amountPaidMinor;
        totalRev += inv.amountPaidMinor;
        if (status == DocumentStatus.overdue) overdueCount++;
      }
    }

    for (final p in payments) {
      if (!p.paymentDate.isBefore(monthStart)) {
        monthRev += p.amountMinor;
      }
    }

    return DashboardData(
      totalInvoices: invoices.length,
      paidCount: paidCount,
      unpaidCount: unpaidCount,
      overdueCount: overdueCount,
      totalRevenueMinor: totalRev,
      outstandingMinor: outstanding,
      paidMinor: paidAmt,
      monthRevenueMinor: monthRev,
      recentInvoices: invoices.take(5).toList(),
      recentPayments: payments.take(5).toList(),
      businessProfile: profiles.isNotEmpty ? profiles.first : null,
    );
  }
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(dashboardProvider);
    final sym = dashAsync.valueOrNull?.businessProfile?.currencySymbol ?? 'Rs.';

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.inkBlack,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Text('IP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('InvoicePro', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.inkBlack, letterSpacing: -0.5))),
                  IconButton(
                    icon: const Icon(Icons.bar_chart_outlined),
                    onPressed: () => context.go('/home/reports'),
                    tooltip: 'Reports',
                  ),
                  IconButton(
                    icon: const Icon(Icons.person_outline_rounded),
                    onPressed: () => context.go('/settings/business-profile'),
                    tooltip: 'Business Profile',
                  ),
                ],
              ),
            ),
          ),
          dashAsync.when(
            loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator())),
            error: (e, _) =>
                SliverFillRemaining(child: Center(child: Text('Error: $e'))),
            data: (data) => SliverList(
              delegate: SliverChildListDelegate([
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(DateFormatter.display(DateTime.now()).toUpperCase(), style: TextStyle(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: AppColors.muted(context))),
                    const SizedBox(height: 7),
                    Text('Good day,\n${data.businessProfile?.ownerName.isNotEmpty == true ? data.businessProfile!.ownerName : 'Business Owner'}', style: const TextStyle(fontSize: 25, height: 1.16, letterSpacing: -0.7, fontWeight: FontWeight.w800, color: AppColors.inkBlack)),
                  ]),
                ),
                _MetricsSection(data: data),
                const SectionHeader(title: 'Quick Actions'),
                _QuickActions(),
                if (data.overdueCount > 0)
                  _OverdueAlert(count: data.overdueCount),
                const SectionHeader(title: 'Recent Documents'),
                if (data.recentInvoices.isEmpty)
                  EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No documents yet',
                    subtitle: 'Create your first invoice to get started',
                    actionLabel: 'Create Invoice',
                    onAction: () => context.go('/documents/invoices/new'),
                  )
                else
                  ...data.recentInvoices
                      .map((inv) => _RecentInvoiceTile(invoice: inv)),
                if (data.recentPayments.isNotEmpty) ...[
                  const SectionHeader(title: 'Recent Payments'),
                  ...data.recentPayments.map((p) => _RecentPaymentTile(
                        payment: p,
                        symbol: sym,
                      )),
                ],
                const SizedBox(height: 80),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsSection extends StatelessWidget {
  const _MetricsSection({required this.data});
  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final sym = data.businessProfile?.currencySymbol ?? 'Rs.';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.inkBlack, AppColors.prussianBlue, AppColors.duskBlue]),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Total sales this month', style: TextStyle(color: Color(0xFFD3DCE5), fontSize: 12)),
              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.white.withAlpha(25), borderRadius: BorderRadius.circular(20)), child: const Text('PKR', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 12),
            Text(CurrencyFormatter.format(data.monthRevenueMinor, symbol: sym), style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
            const SizedBox(height: 5),
            Text('Collected from ${data.totalInvoices} invoices', style: const TextStyle(color: Color(0xFFB7C4D2), fontSize: 11)),
            const SizedBox(height: 15),
            Row(
              children: List.generate(
                7,
                (i) => Expanded(
                  child: Container(
                    height: [22.0, 34.0, 27.0, 43.0, 36.0, 49.0, 57.0][i],
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9EB3C9).withAlpha(150),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _MiniStat(icon: Icons.description_outlined, value: '${data.totalInvoices}', label: 'Invoices', tint: AppColors.invoiceBlue, iconColor: const Color(0xFF315F8E))),
          const SizedBox(width: 8),
          Expanded(child: _MiniStat(icon: Icons.check_circle_outline, value: '${data.paidCount}', label: 'Paid', tint: AppColors.receiptGreen, iconColor: const Color(0xFF3F8065))),
          const SizedBox(width: 8),
          Expanded(child: _MiniStat(icon: Icons.pending_actions_outlined, value: '${data.unpaidCount}', label: 'Pending', tint: AppColors.quoteSand, iconColor: const Color(0xFF9A7440))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _MetricCard(label: 'Outstanding', value: CurrencyFormatter.formatCompact(data.outstandingMinor, symbol: sym), sub: '${data.unpaidCount} unpaid', valueColor: data.outstandingMinor > 0 ? AppColors.warning : null)),
          const SizedBox(width: 10),
          Expanded(child: _MetricCard(label: 'Collected', value: CurrencyFormatter.formatCompact(data.paidMinor, symbol: sym), sub: '${data.paidCount} paid', valueColor: AppColors.success)),
        ]),
      ]),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.value, required this.label, required this.tint, required this.iconColor});
  final IconData icon; final String value; final String label; final Color tint; final Color iconColor;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.lightDivider), borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 28, height: 28, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 16, color: iconColor)), const SizedBox(height: 8), Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.inkBlack)), Text(label, style: TextStyle(fontSize: 10, color: AppColors.muted(context)))]));
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(
      {required this.label, required this.value, this.sub, this.valueColor});
  final String label;
  final String value;
  final String? sub;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted(context),
                  letterSpacing: 0.3)),
          const SizedBox(height: 6),
          Text(value,
              style: AppTextStyles.moneyMedium.copyWith(
                  color: valueColor ?? Theme.of(context).colorScheme.onSurface)),
          if (sub != null)
            Text(sub!,
                style:
                    TextStyle(fontSize: 11, color: AppColors.muted(context))),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _ActionChip(
              label: 'New Invoice',
              icon: Icons.add,
              onTap: () => context.go('/documents/invoices/new')),
          _ActionChip(
              label: 'New Quotation',
              icon: Icons.description_outlined,
              onTap: () => context.go('/documents/quotations/new')),
          _ActionChip(
              label: 'Create Receipt',
              icon: Icons.receipt_outlined,
              onTap: () => context.go('/home/payments/new')),
          _ActionChip(
              label: 'Add Customer',
              icon: Icons.person_add_outlined,
              onTap: () => context.go('/home/customers/new')),
          _ActionChip(
              label: 'Add Product',
              icon: Icons.add_box_outlined,
              onTap: () => context.go('/home/products/new')),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip(
      {required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Fixed colors (same approach as _MiniStat) so the label is always
    // visible regardless of what the global theme does to chip text.
    const labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.inkBlack,
    );
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppColors.duskBlue),
      label: Text(label, style: labelStyle),
      labelStyle: labelStyle,
      onPressed: onTap,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      side: const BorderSide(color: AppColors.lightDivider),
    );
  }
}

class _OverdueAlert extends StatelessWidget {
  const _OverdueAlert({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.overdue.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.overdue.withAlpha(80)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: AppColors.overdue, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$count invoice${count > 1 ? 's are' : ' is'} overdue',
                style: const TextStyle(
                    color: AppColors.overdue,
                    fontWeight: FontWeight.w600,
                    fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => context.go('/documents'),
              style: TextButton.styleFrom(foregroundColor: AppColors.overdue),
              child: const Text('View'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentInvoiceTile extends StatelessWidget {
  const _RecentInvoiceTile({required this.invoice});
  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final status = DocumentStatus.effectiveInvoiceStatus(
      storedStatus: invoice.status,
      dueDate: invoice.dueDate,
    );
    return ListTile(
      onTap: () => context.go('/documents/invoices/${invoice.id}'),
      title: Text(invoice.invoiceNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(DateFormatter.display(invoice.issueDate),
          style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            CurrencyFormatter.format(invoice.totalMinor,
                symbol: invoice.currencySymbol),
            style: AppTextStyles.moneySmall,
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _statusColor(status).withAlpha(30),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(status.displayName,
                style: TextStyle(
                    fontSize: 10,
                    color: _statusColor(status),
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Color _statusColor(DocumentStatus s) {
    switch (s) {
      case DocumentStatus.paid:
        return AppColors.success;
      case DocumentStatus.overdue:
        return AppColors.overdue;
      case DocumentStatus.partiallyPaid:
        return AppColors.warning;
      default:
        return AppColors.textMuted;
    }
  }
}

class _RecentPaymentTile extends StatelessWidget {
  const _RecentPaymentTile({required this.payment, required this.symbol});
  final Payment payment;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final method = PaymentMethod.fromString(payment.method).displayName;
    return ListTile(
      onTap: () => context.go('/home/payments'),
      leading: const Icon(Icons.payments_outlined,
          size: 20, color: AppColors.success),
      title: Text(payment.paymentNumber,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(
          '${DateFormatter.display(payment.paymentDate)} • $method',
          style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
      trailing: Text(
        CurrencyFormatter.format(payment.amountMinor, symbol: symbol),
        style: AppTextStyles.moneySmall.copyWith(color: AppColors.success),
      ),
    );
  }
}
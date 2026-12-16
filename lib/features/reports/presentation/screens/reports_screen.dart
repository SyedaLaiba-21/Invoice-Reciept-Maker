import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/enums/document_status.dart';

enum ReportPeriod { allTime, thisMonth, last30Days, thisYear, custom }

class ReportFilter {
  final ReportPeriod period;
  final DateTimeRange? customRange;

  const ReportFilter({this.period = ReportPeriod.allTime, this.customRange});

  DateTimeRange? resolvedRange([DateTime? now]) {
    final current = now ?? DateTime.now();
    switch (period) {
      case ReportPeriod.allTime:
        return null;
      case ReportPeriod.thisMonth:
        return DateTimeRange(
          start: DateFormatter.startOfMonth(current),
          end: DateFormatter.endOfMonth(current),
        );
      case ReportPeriod.last30Days:
        return DateTimeRange(
          start: DateFormatter.startOfDay(
              current.subtract(const Duration(days: 29))),
          end: DateTime(
              current.year, current.month, current.day, 23, 59, 59),
        );
      case ReportPeriod.thisYear:
        return DateTimeRange(
          start: DateTime(current.year, 1, 1),
          end: DateTime(current.year, 12, 31, 23, 59, 59),
        );
      case ReportPeriod.custom:
        if (customRange == null) return null;
        return DateTimeRange(
          start: DateFormatter.startOfDay(customRange!.start),
          end: DateTime(customRange!.end.year, customRange!.end.month,
              customRange!.end.day, 23, 59, 59),
        );
    }
  }
}

class _ReportData {
  final int totalSalesMinor;
  final int totalCollectedMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final int invoiceCount;
  final int paidCount;
  final int unpaidCount;
  final int overdueCount;
  final String currencySymbol;
  final Map<String, int> monthlyRevenue;
  final List<_CustomerSummary> topCustomers;

  const _ReportData({
    required this.totalSalesMinor,
    required this.totalCollectedMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.invoiceCount,
    required this.paidCount,
    required this.unpaidCount,
    required this.overdueCount,
    required this.currencySymbol,
    required this.monthlyRevenue,
    required this.topCustomers,
  });
}

class _CustomerSummary {
  final int? customerId;
  final String name;
  final int totalMinor;
  final int paidMinor;
  const _CustomerSummary(
      {this.customerId,
      required this.name,
      required this.totalMinor,
      required this.paidMinor});
}

final reportFilterProvider = StateProvider<ReportFilter>(
  (ref) => const ReportFilter(),
);

final _repInvoicesStream = StreamProvider<List<Invoice>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.invoices).watch();
});

final _repCustomersStream = StreamProvider<List<Customer>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.customers).watch();
});

final _repProfilesStream = StreamProvider<List<BusinessProfile>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.businessProfiles).watch();
});

final reportsProvider = Provider<AsyncValue<_ReportData>>((ref) {
  final invAsync = ref.watch(_repInvoicesStream);
  final custAsync = ref.watch(_repCustomersStream);
  final profAsync = ref.watch(_repProfilesStream);
  final filter = ref.watch(reportFilterProvider);

  if (invAsync.hasError) {
    return AsyncValue.error(invAsync.error!, invAsync.stackTrace!);
  }
  if (custAsync.hasError) {
    return AsyncValue.error(custAsync.error!, custAsync.stackTrace!);
  }
  if (profAsync.hasError) {
    return AsyncValue.error(profAsync.error!, profAsync.stackTrace!);
  }
  if (!invAsync.hasValue || !custAsync.hasValue || !profAsync.hasValue) {
    return const AsyncValue.loading();
  }

  final now = DateTime.now();
  final range = filter.resolvedRange(now);
  final invoices = invAsync.value!.where((inv) {
    if (range == null) return true;
    return !inv.issueDate.isBefore(range.start) &&
        !inv.issueDate.isAfter(range.end);
  }).toList();
  final customers = custAsync.value!;
  final profiles = profAsync.value!;
  final sym = profiles.isNotEmpty ? profiles.first.currencySymbol : 'Rs.';

  int totalSales = 0, totalCollected = 0, outstanding = 0, overdueMoney = 0;
  int paidCount = 0, unpaidCount = 0, overdueCount = 0;
  final Map<String, int> monthRev = {};
  final Map<int?, List<Invoice>> byCustomer = {};

  for (final inv in invoices) {
    final status = DocumentStatus.effectiveInvoiceStatus(
      storedStatus: inv.status,
      dueDate: inv.dueDate,
      referenceNow: now,
    );
    if (status == DocumentStatus.cancelled || status == DocumentStatus.draft) {
      continue;
    }
    totalSales += inv.totalMinor;
    totalCollected += inv.amountPaidMinor;
    if (status != DocumentStatus.paid) {
      final rem = inv.totalMinor - inv.amountPaidMinor;
      if (rem > 0) outstanding += rem;
      if (status == DocumentStatus.overdue) {
        overdueCount++;
        if (rem > 0) overdueMoney += rem;
      }
    }
    if (status == DocumentStatus.paid) {
      paidCount++;
    } else {
      unpaidCount++;
    }
    final key =
        '${inv.issueDate.year}-${inv.issueDate.month.toString().padLeft(2, '0')}';
    monthRev[key] = (monthRev[key] ?? 0) + inv.amountPaidMinor;
    byCustomer[inv.customerId] = [...(byCustomer[inv.customerId] ?? []), inv];
  }

  final customerMap = {for (final c in customers) c.id: c.name};

  final summaries = byCustomer.entries.map((e) {
    final invs = e.value;
    final total = invs.fold(0, (s, i) => s + i.totalMinor);
    final paid = invs.fold(0, (s, i) => s + i.amountPaidMinor);
    final name =
        e.key != null ? (customerMap[e.key] ?? 'Customer ${e.key}') : 'Walk-in';
    return _CustomerSummary(
        customerId: e.key, name: name, totalMinor: total, paidMinor: paid);
  }).toList();
  summaries.sort((a, b) => b.totalMinor.compareTo(a.totalMinor));

  return AsyncValue.data(_ReportData(
    totalSalesMinor: totalSales,
    totalCollectedMinor: totalCollected,
    outstandingMinor: outstanding,
    overdueMinor: overdueMoney,
    invoiceCount: paidCount + unpaidCount,
    paidCount: paidCount,
    unpaidCount: unpaidCount,
    overdueCount: overdueCount,
    currencySymbol: sym,
    monthlyRevenue: monthRev,
    topCustomers: summaries.take(10).toList(),
  ));
});

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  String _periodLabel(ReportPeriod p, DateTimeRange? custom) {
    switch (p) {
      case ReportPeriod.allTime:
        return 'All Time';
      case ReportPeriod.thisMonth:
        return 'This Month';
      case ReportPeriod.last30Days:
        return 'Last 30 Days';
      case ReportPeriod.thisYear:
        return 'This Year';
      case ReportPeriod.custom:
        if (custom == null) return 'Custom';
        return '${DateFormatter.display(custom.start)} - ${DateFormatter.display(custom.end)}';
    }
  }

  Future<void> _selectPeriod(
      BuildContext context, WidgetRef ref, ReportPeriod p) async {
    if (p == ReportPeriod.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year + 2),
        initialDateRange: ref.read(reportFilterProvider).customRange ??
            DateTimeRange(
              start: DateFormatter.startOfMonth(now),
              end: now,
            ),
      );
      if (picked != null) {
        ref.read(reportFilterProvider.notifier).state =
            ReportFilter(period: ReportPeriod.custom, customRange: picked);
      }
    } else {
      ref.read(reportFilterProvider.notifier).state = ReportFilter(period: p);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(reportsProvider);
    final filter = ref.watch(reportFilterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: reportsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (data) => ListView(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: ReportPeriod.values
                    .map((p) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              _periodLabel(
                                  p,
                                  p == ReportPeriod.custom
                                      ? filter.customRange
                                      : null),
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: filter.period == p,
                            onSelected: (_) => _selectPeriod(context, ref, p),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SectionHeader(title: 'Overview'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                Row(children: [
                  Expanded(
                      child: _Metric(
                          label: 'Total Sales',
                          value: CurrencyFormatter.formatCompact(
                              data.totalSalesMinor,
                              symbol: data.currencySymbol),
                          sub: '${data.invoiceCount} invoices')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Metric(
                          label: 'Collected',
                          value: CurrencyFormatter.formatCompact(
                              data.totalCollectedMinor,
                              symbol: data.currencySymbol),
                          sub: '${data.paidCount} paid',
                          valueColor: AppColors.success)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: _Metric(
                          label: 'Outstanding',
                          value: CurrencyFormatter.formatCompact(
                              data.outstandingMinor,
                              symbol: data.currencySymbol),
                          sub: '${data.unpaidCount} unpaid',
                          valueColor: data.outstandingMinor > 0
                              ? AppColors.warning
                              : null)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Metric(
                          label: 'Overdue',
                          value: CurrencyFormatter.formatCompact(
                              data.overdueMinor,
                              symbol: data.currencySymbol),
                          sub: '${data.overdueCount} overdue',
                          valueColor:
                              data.overdueCount > 0 ? AppColors.error : null)),
                ]),
              ]),
            ),
            const SectionHeader(title: 'Monthly Revenue'),
            if (data.monthlyRevenue.isEmpty)
              Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No data in selected period',
                      style: TextStyle(color: AppColors.muted(context))))
            else
              ...(_buildMonthlyList(context, data.monthlyRevenue, data.currencySymbol)),
            const SectionHeader(title: 'Top Customers'),
            if (data.topCustomers.isEmpty)
              Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No customer data in selected period',
                      style: TextStyle(color: AppColors.muted(context))))
            else
              ...data.topCustomers.map((c) => ListTile(
                    dense: true,
                    title: Text(c.name,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500)),
                    subtitle: Text(
                        'Collected: ${CurrencyFormatter.format(c.paidMinor, symbol: data.currencySymbol)}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.success)),
                    trailing: Text(
                        CurrencyFormatter.format(c.totalMinor,
                            symbol: data.currencySymbol),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            fontFeatures: [FontFeature.tabularFigures()])),
                  )),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMonthlyList(
      BuildContext context, Map<String, int> monthly, String sym) {
    final sorted = monthly.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final maxVal = sorted.fold(0, (m, e) => e.value > m ? e.value : m);
    return sorted.map((e) {
      final pct = maxVal > 0 ? e.value / maxVal : 0.0;
      final parts = e.key.split('-');
      final label = '${_monthAbbr(int.parse(parts[1]))} ${parts[0]}';
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(children: [
          SizedBox(
              width: 72,
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12, color: AppColors.muted(context)))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: pct,
                backgroundColor: AppColors.muted(context).withAlpha(40),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.duskBlue),
                minHeight: 10,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(CurrencyFormatter.formatCompact(e.value, symbol: sym),
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()]),
                textAlign: TextAlign.right),
          ),
        ]),
      );
    }).toList();
  }

  String _monthAbbr(int m) => [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ][m - 1];
}

class _Metric extends StatelessWidget {
  const _Metric(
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
          border: Border.all(color: Theme.of(context).dividerColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.muted(context))),
        const SizedBox(height: 4),
        Text(value, style: AppTextStyles.moneyMedium.copyWith(color: valueColor)),
        if (sub != null)
          Text(sub!,
              style:
                  TextStyle(fontSize: 11, color: AppColors.muted(context))),
      ]),
    );
  }
}

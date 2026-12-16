import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';

final paymentsStreamProvider = StreamProvider<List<Payment>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.payments)..orderBy([(t) => OrderingTerm.desc(t.paymentDate)])).watch();
});

class PaymentsListScreen extends ConsumerWidget {
  const PaymentsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(paymentsStreamProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: paymentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (payments) {
          if (payments.isEmpty) {
            return EmptyState(
              icon: Icons.payments_outlined,
              title: 'No payments recorded',
              subtitle: 'Record a payment against an invoice',
              actionLabel: 'Record Payment',
              onAction: () => context.go('/home/payments/new'),
            );
          }
          return ListView.separated(
            itemCount: payments.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => _PaymentTile(payment: payments[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/home/payments/new'),
        child: const Icon(Icons.add),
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
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: AppColors.success.withAlpha(30), borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.payments_outlined, color: AppColors.success, size: 18),
      ),
      title: Text(payment.paymentNumber, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text('${DateFormatter.display(payment.paymentDate)} • ${payment.method}', style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
      trailing: Text(CurrencyFormatter.format(payment.amountMinor), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.success, fontFeatures: [FontFeature.tabularFigures()])),
    );
  }
}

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

final receiptsStreamProvider = StreamProvider<List<Receipt>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.receipts)..orderBy([(t) => OrderingTerm.desc(t.receiptDate)])).watch();
});

class ReceiptsListScreen extends ConsumerWidget {
  const ReceiptsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(receiptsStreamProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Receipts')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (receipts) {
          if (receipts.isEmpty) return const EmptyState(icon: Icons.receipt_outlined, title: 'No receipts yet', subtitle: 'Receipts are generated when you record a payment');
          return ListView.separated(
            itemCount: receipts.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => ListTile(
              onTap: () => context.go('/home/receipts/${receipts[i].id}'),
              leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.success.withAlpha(30), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.receipt_outlined, color: AppColors.success, size: 18)),
              title: Text(receipts[i].receiptNumber, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(DateFormatter.display(receipts[i].receiptDate), style: TextStyle(fontSize: 12, color: AppColors.muted(context))),
              trailing: Text(CurrencyFormatter.format(receipts[i].amountMinor), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.success, fontFeatures: [FontFeature.tabularFigures()])),
            ),
          );
        },
      ),
    );
  }
}

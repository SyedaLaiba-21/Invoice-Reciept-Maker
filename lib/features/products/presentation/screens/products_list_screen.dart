import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/confirm_dialog.dart';

final productsProvider = StreamProvider<List<Product>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.products)..where((t) => t.isActive.equals(true))..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
});

class ProductsListScreen extends ConsumerStatefulWidget {
  const ProductsListScreen({super.key});
  @override
  ConsumerState<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends ConsumerState<ProductsListScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products & Services'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            onPressed: () => context.go('/home/products/new'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Search products...', prefixIcon: Icon(Icons.search, size: 20), contentPadding: EdgeInsets.symmetric(vertical: 10)),
              onChanged: (v) => setState(() => _search = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (products) {
                final filtered = _search.isEmpty
                    ? products
                    : products.where((p) => p.name.toLowerCase().contains(_search) || (p.description?.toLowerCase().contains(_search) ?? false)).toList();
                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: _search.isEmpty ? 'No products yet' : 'No results',
                    subtitle: _search.isEmpty ? 'Add products and services to your catalog' : null,
                    actionLabel: _search.isEmpty ? 'Add Product' : null,
                    onAction: _search.isEmpty ? () => context.go('/home/products/new') : null,
                  );
                }
                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) => _ProductTile(product: filtered[i]),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => context.go('/home/products/new'), child: const Icon(Icons.add)),
    );
  }
}

class _ProductTile extends ConsumerWidget {
  const _ProductTile({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: AppColors.duskBlue.withAlpha(30), borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.inventory_2_outlined, color: AppColors.duskBlue, size: 18),
      ),
      title: Text(product.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
      subtitle: Text(
        [
          if (product.category != null) product.category!,
          product.unitType,
        ].join(' • '),
        style: TextStyle(fontSize: 11, color: AppColors.muted(context)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(CurrencyFormatter.format(product.unitPriceMinor), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, size: 18, color: AppColors.muted(context)),
            onSelected: (action) async {
              if (action == 'edit') context.go('/home/products/${product.id}/edit');
              if (action == 'delete') {
                final ok = await showConfirmDialog(context, title: 'Delete Product', message: 'Delete "${product.name}"?', isDestructive: true, confirmLabel: 'Delete');
                if (ok) {
                  final db = ref.read(databaseProvider);
                  await (db.update(db.products)
                        ..where((t) => t.id.equals(product.id)))
                      .write(ProductsCompanion(
                    isActive: const Value(false),
                    updatedAt: Value(DateTime.now()),
                  ));
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: AppColors.error))),
            ],
          ),
        ],
      ),
    );
  }
}

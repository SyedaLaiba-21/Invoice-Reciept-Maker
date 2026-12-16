// lib/core/widgets/line_item_editor.dart
import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import '../database/app_database.dart';
import '../theme/app_colors.dart';
import '../utils/currency_formatter.dart';
import '../../shared/models/document_totals.dart';

class EditableLineItem {
  int? productId;
  String description;
  String unitType;
  double quantity;
  int unitPriceMinor;
  double taxRate;
  double discountPercent;

  EditableLineItem({
    this.productId,
    this.description = '',
    this.unitType = 'unit',
    this.quantity = 1.0,
    this.unitPriceMinor = 0,
    this.taxRate = 0.0,
    this.discountPercent = 0.0,
  });

  int get lineTotal => LineItemInput(
        quantity: quantity,
        unitPriceMinor: unitPriceMinor,
        discountPercent: discountPercent,
        taxRate: taxRate,
      ).lineTotal;
}

/// Shows a bottom sheet to select a product/service from the catalog.
Future<Product?> showProductPickerSheet(
  BuildContext context,
  AppDatabase db, {
  String currencySymbol = 'Rs.',
}) async {
  final products = await (db.select(db.products)
        ..where((t) => t.isActive.equals(true))
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .get();
  if (!context.mounted) return null;

  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Pick from Catalog',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          const Divider(height: 1),
          Expanded(
            child: products.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No catalog products yet.\nYou can add ad-hoc items directly or create products in Products & Services.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted(context)),
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: scrollCtrl,
                    itemCount: products.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final p = products[i];
                      return ListTile(
                        title: Text(p.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w500, fontSize: 14)),
                        subtitle: Text(
                          [
                            if (p.description != null &&
                                p.description!.isNotEmpty)
                              p.description!,
                            'Tax: ${p.defaultTaxRate}%',
                            p.unitType,
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: AppColors.muted(context)),
                        ),
                        trailing: Text(
                          CurrencyFormatter.format(p.unitPriceMinor,
                              symbol: currencySymbol),
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              fontFeatures: [FontFeature.tabularFigures()]),
                        ),
                        onTap: () => Navigator.of(ctx).pop(p),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

class LineItemEditorCard extends StatefulWidget {
  const LineItemEditorCard({
    super.key,
    required this.item,
    required this.index,
    required this.currencySymbol,
    required this.onChange,
    required this.onPickProduct,
    this.onDelete,
  });

  final EditableLineItem item;
  final int index;
  final String currencySymbol;
  final VoidCallback onChange;
  final Future<Product?> Function() onPickProduct;
  final VoidCallback? onDelete;

  @override
  State<LineItemEditorCard> createState() => _LineItemEditorCardState();
}

class _LineItemEditorCardState extends State<LineItemEditorCard> {
  late TextEditingController _descCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _taxCtrl;
  late TextEditingController _discCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _qtyCtrl = TextEditingController(text: widget.item.quantity.toString());
    _priceCtrl = TextEditingController(
        text: CurrencyFormatter.toDisplayString(widget.item.unitPriceMinor));
    _taxCtrl = TextEditingController(text: widget.item.taxRate.toString());
    _discCtrl =
        TextEditingController(text: widget.item.discountPercent.toString());
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _taxCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  void _update() {
    widget.item.description = _descCtrl.text;
    widget.item.quantity = double.tryParse(_qtyCtrl.text) ?? 1.0;
    widget.item.unitPriceMinor =
        CurrencyFormatter.toMinor(double.tryParse(_priceCtrl.text) ?? 0.0);
    widget.item.taxRate = double.tryParse(_taxCtrl.text) ?? 0.0;
    widget.item.discountPercent = double.tryParse(_discCtrl.text) ?? 0.0;
    widget.onChange();
  }

  Future<void> _pickFromCatalog() async {
    final p = await widget.onPickProduct();
    if (p == null || !mounted) return;
    final desc = (p.description != null && p.description!.trim().isNotEmpty)
        ? '${p.name} - ${p.description!.trim()}'
        : p.name;
    widget.item.productId = p.id;
    widget.item.description = desc;
    widget.item.unitType = p.unitType;
    widget.item.unitPriceMinor = p.unitPriceMinor;
    widget.item.taxRate = p.defaultTaxRate;

    _descCtrl.text = desc;
    _priceCtrl.text = CurrencyFormatter.toDisplayString(p.unitPriceMinor);
    _taxCtrl.text = p.defaultTaxRate.toString();
    widget.onChange();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${widget.index + 1}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              TextButton.icon(
                onPressed: _pickFromCatalog,
                icon: const Icon(Icons.inventory_2_outlined, size: 15),
                label: const Text('Catalog', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              if (widget.onDelete != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: Icon(Icons.close,
                      size: 18, color: AppColors.muted(context)),
                  onPressed: widget.onDelete,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
                labelText: 'Description', isDense: true),
            onChanged: (_) => _update(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Qty', isDense: true),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _update(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _priceCtrl,
                  decoration: InputDecoration(
                      labelText: 'Unit Price',
                      prefixText: '${widget.currencySymbol} ',
                      isDense: true),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _update(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taxCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Tax %', suffixText: '%', isDense: true),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _update(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _discCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Disc %', suffixText: '%', isDense: true),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _update(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    CurrencyFormatter.format(widget.item.lineTotal,
                        symbol: widget.currencySymbol),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DocumentAdjustmentsSection extends StatelessWidget {
  const DocumentAdjustmentsSection({
    super.key,
    required this.discountController,
    required this.taxController,
    required this.isDiscountPercent,
    required this.currencySymbol,
    required this.onToggleDiscountType,
    required this.onChanged,
  });

  final TextEditingController discountController;
  final TextEditingController taxController;
  final bool isDiscountPercent;
  final String currencySymbol;
  final ValueChanged<bool> onToggleDiscountType;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: discountController,
                decoration: InputDecoration(
                  labelText:
                      isDiscountPercent ? 'Doc Discount (%)' : 'Doc Discount',
                  prefixText: isDiscountPercent ? null : '$currencySymbol ',
                  suffixText: isDiscountPercent ? '%' : null,
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => onChanged(),
              ),
            ),
            const SizedBox(width: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<bool>(value: false, label: Text(currencySymbol)),
                const ButtonSegment<bool>(value: true, label: Text('%')),
              ],
              selected: {isDiscountPercent},
              onSelectionChanged: (s) => onToggleDiscountType(s.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: taxController,
          decoration: const InputDecoration(
            labelText: 'Overall Document Tax (%)',
            suffixText: '%',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => onChanged(),
        ),
      ],
    );
  }
}

class DocumentTotalsCard extends StatelessWidget {
  const DocumentTotalsCard({
    super.key,
    required this.totals,
    required this.symbol,
  });

  final DocumentTotals totals;
  final String symbol;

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
        children: [
          _TotalLineRow(
            'Subtotal',
            CurrencyFormatter.format(totals.subtotalMinor, symbol: symbol),
          ),
          if (totals.discountMinor > 0)
            _TotalLineRow(
              'Discount',
              '- ${CurrencyFormatter.format(totals.discountMinor, symbol: symbol)}',
              valueColor: AppColors.success,
            ),
          if (totals.taxMinor > 0)
            _TotalLineRow(
              'Tax',
              CurrencyFormatter.format(totals.taxMinor, symbol: symbol),
            ),
          const Divider(height: 16),
          _TotalLineRow(
            'Total',
            CurrencyFormatter.format(totals.totalMinor, symbol: symbol),
            bold: true,
          ),
        ],
      ),
    );
  }
}

class _TotalLineRow extends StatelessWidget {
  const _TotalLineRow(this.label, this.value,
      {this.bold = false, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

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
                  color: valueColor,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}

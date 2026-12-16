import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.productId});
  final int? productId;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _taxCtrl = TextEditingController(text: '0');
  final _unitCtrl = TextEditingController(text: 'unit');
  final _categoryCtrl = TextEditingController();
  bool _isLoading = false;
  bool get _isEdit => widget.productId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final p = await (db.select(db.products)..where((t) => t.id.equals(widget.productId!))).getSingleOrNull();
    if (p == null || !mounted) return;
    _nameCtrl.text = p.name;
    _descCtrl.text = p.description ?? '';
    _priceCtrl.text = CurrencyFormatter.toDisplayString(p.unitPriceMinor);
    _taxCtrl.text = p.defaultTaxRate.toString();
    _unitCtrl.text = p.unitType;
    _categoryCtrl.text = p.category ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _descCtrl.dispose(); _priceCtrl.dispose();
    _taxCtrl.dispose(); _unitCtrl.dispose(); _categoryCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final db = ref.read(databaseProvider);
      final priceMinor = CurrencyFormatter.toMinor(double.tryParse(_priceCtrl.text) ?? 0.0);
      final companion = ProductsCompanion(
        name: Value(_nameCtrl.text.trim()),
        description: Value(_descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim()),
        unitPriceMinor: Value(priceMinor),
        defaultTaxRate: Value(double.tryParse(_taxCtrl.text) ?? 0.0),
        unitType: Value(_unitCtrl.text.trim().isEmpty ? 'unit' : _unitCtrl.text.trim()),
        category: Value(_categoryCtrl.text.trim().isEmpty ? null : _categoryCtrl.text.trim()),
        updatedAt: Value(DateTime.now()),
      );
      if (_isEdit) {
        await (db.update(db.products)..where((t) => t.id.equals(widget.productId!))).write(companion);
      } else {
        await db.into(db.products).insert(companion);
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Product' : 'New Product')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name *'), validator: (v) => Validators.required(v, 'Name'), textCapitalization: TextCapitalization.words),
            const SizedBox(height: 14),
            TextFormField(controller: _descCtrl, decoration: const InputDecoration(labelText: 'Description'), maxLines: 3, minLines: 2),
            const SizedBox(height: 14),
            TextFormField(controller: _priceCtrl, decoration: const InputDecoration(labelText: 'Unit Price *', prefixText: 'Rs. '), keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: (v) => Validators.nonNegativeNumber(v, 'Price')),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: TextFormField(controller: _taxCtrl, decoration: const InputDecoration(labelText: 'Tax Rate (%)', suffixText: '%'), keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: Validators.taxRate)),
              const SizedBox(width: 10),
              Expanded(child: TextFormField(controller: _unitCtrl, decoration: const InputDecoration(labelText: 'Unit Type'))),
            ]),
            const SizedBox(height: 14),
            TextFormField(controller: _categoryCtrl, decoration: const InputDecoration(labelText: 'Category (optional)')),
            const SizedBox(height: 28),
            AppButton(label: _isEdit ? 'Save Changes' : 'Add Product', isLoading: _isLoading, onPressed: _save),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

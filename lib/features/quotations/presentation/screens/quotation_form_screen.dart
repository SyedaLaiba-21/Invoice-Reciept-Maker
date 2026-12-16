import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/line_item_editor.dart';
import '../../../../shared/models/document_totals.dart';
import '../../../signatures/presentation/screens/signature_pad_screen.dart';

class QuotationFormScreen extends ConsumerStatefulWidget {
  const QuotationFormScreen({super.key, this.quotationId});
  final int? quotationId;

  @override
  ConsumerState<QuotationFormScreen> createState() =>
      _QuotationFormScreenState();
}

class _QuotationFormScreenState extends ConsumerState<QuotationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();
  final _docDiscountCtrl = TextEditingController(text: '0');
  final _docTaxCtrl = TextEditingController(text: '0');

  int? _customerId;
  String? _customerName;
  DateTime _issueDate = DateTime.now();
  DateTime _validUntil = DateTime.now().add(const Duration(days: 30));
  String _currencySymbol = 'Rs.';
  String _currencyCode = 'PKR';
  String? _signaturePath;
  bool _isDiscountPercent = false;
  final List<EditableLineItem> _items = [];
  bool _isLoading = false;
  bool _isSaving = false;
  bool get _isEdit => widget.quotationId != null;

  @override
  void initState() {
    super.initState();
    _items.add(EditableLineItem());
    _loadDefaults();
    if (_isEdit) _loadExisting();
  }

  Future<void> _loadDefaults() async {
    final db = ref.read(databaseProvider);
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isNotEmpty && mounted) {
      setState(() {
        if (!_isEdit) {
          _currencyCode = profiles.first.currencyCode;
          _currencySymbol = profiles.first.currencySymbol;
          for (final item in _items) {
            item.taxRate = profiles.first.defaultTaxRate;
          }
        }
      });
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _isLoading = true);
    try {
      final db = ref.read(databaseProvider);
      final q = await (db.select(db.quotations)
            ..where((t) => t.id.equals(widget.quotationId!)))
          .getSingleOrNull();
      if (q == null || !mounted) return;
      final qItems = await (db.select(db.quotationItems)
            ..where((t) => t.quotationId.equals(widget.quotationId!))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      setState(() {
        _customerId = q.customerId;
        final snap = q.customerSnapshot;
        if (snap != null) {
          try {
            final m = jsonDecode(snap) as Map<String, dynamic>;
            _customerName = m['name'] as String?;
          } catch (_) {}
        }
        _issueDate = q.issueDate;
        _validUntil = q.validUntil;
        _notesCtrl.text = q.notes ?? '';
        _termsCtrl.text = q.terms ?? '';
        if (q.discountPercent > 0) {
          _isDiscountPercent = true;
          _docDiscountCtrl.text = q.discountPercent.toString();
        } else {
          _isDiscountPercent = false;
          _docDiscountCtrl.text =
              CurrencyFormatter.toDisplayString(q.discountMinor);
        }
        _docTaxCtrl.text = q.taxPercent.toString();
        _signaturePath = q.signaturePath;
        _currencyCode = q.currencyCode;
        _currencySymbol = q.currencySymbol;
        _items.clear();
        for (final item in qItems) {
          _items.add(EditableLineItem(
              productId: item.productId,
              description: item.description,
              unitType: item.unitType,
              quantity: item.quantity,
              unitPriceMinor: item.unitPriceMinor,
              taxRate: item.taxRate,
              discountPercent: item.discountPercent));
        }
        if (_items.isEmpty) _items.add(EditableLineItem());
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _termsCtrl.dispose();
    _docDiscountCtrl.dispose();
    _docTaxCtrl.dispose();
    super.dispose();
  }

  double get _docDiscountPercent =>
      _isDiscountPercent ? (double.tryParse(_docDiscountCtrl.text) ?? 0.0) : 0.0;

  double get _docTaxPercent => double.tryParse(_docTaxCtrl.text) ?? 0.0;

  DocumentTotals get _totals {
    final lineInputs = _items
        .map((i) => LineItemInput(
              quantity: i.quantity,
              unitPriceMinor: i.unitPriceMinor,
              discountPercent: i.discountPercent,
              taxRate: i.taxRate,
            ))
        .toList();
    final docDiscMinor = _isDiscountPercent
        ? 0
        : CurrencyFormatter.toMinor(
            double.tryParse(_docDiscountCtrl.text) ?? 0.0);
    return DocumentTotals.compute(
      items: lineInputs,
      documentDiscountMinor: docDiscMinor,
      documentDiscountPercent: _docDiscountPercent,
      documentTaxPercent: _docTaxPercent,
    );
  }

  Future<void> _pickCustomer() async {
    final db = ref.read(databaseProvider);
    final customers = await (db.select(db.customers)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Column(children: [
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Select Customer',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              controller: scrollCtrl,
              itemCount: customers.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final c = customers[i];
                return ListTile(
                  title: Text(c.name),
                  onTap: () {
                    setState(() {
                      _customerId = c.id;
                      _customerName = c.name;
                    });
                    Navigator.of(ctx).pop();
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _pickDate(bool isValidUntil) async {
    final initial = isValidUntil ? _validUntil : _issueDate;
    final picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035));
    if (picked != null && mounted) {
      setState(() {
        if (isValidUntil) {
          _validUntil = picked;
        } else {
          _issueDate = picked;
        }
      });
    }
  }

  Future<String> _generateQuotationNumber(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) return 'QUO-001';
    final profile = profiles.first;
    final num = profile.nextQuotationNumber;
    await (db.update(db.businessProfiles)
          ..where((t) => t.id.equals(profile.id)))
        .write(
            BusinessProfilesCompanion(nextQuotationNumber: Value(num + 1)));
    return '${profile.quotationPrefix}${num.toString().padLeft(3, '0')}';
  }

  Future<void> _save({String status = 'draft'}) async {
    if (!_formKey.currentState!.validate()) return;
    final validItems =
        _items.where((i) => i.description.trim().isNotEmpty).toList();
    if (validItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add at least one line item')));
      return;
    }
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final db = ref.read(databaseProvider);
      final totals = _totals;
      final customerSnapshot = _customerId != null
          ? jsonEncode({'id': _customerId, 'name': _customerName})
          : null;

      await db.transaction(() async {
        late int qId;
        if (_isEdit) {
          qId = widget.quotationId!;
          await (db.update(db.quotations)..where((t) => t.id.equals(qId)))
              .write(QuotationsCompanion(
            customerId: Value(_customerId),
            customerSnapshot: Value(customerSnapshot),
            issueDate: Value(_issueDate),
            validUntil: Value(_validUntil),
            subtotalMinor: Value(totals.subtotalMinor),
            discountMinor: Value(totals.discountMinor),
            discountPercent: Value(_docDiscountPercent),
            taxMinor: Value(totals.taxMinor),
            taxPercent: Value(_docTaxPercent),
            totalMinor: Value(totals.totalMinor),
            notes: Value(
                _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim()),
            terms: Value(
                _termsCtrl.text.trim().isEmpty ? null : _termsCtrl.text.trim()),
            status: Value(status),
            signaturePath: Value(_signaturePath),
            updatedAt: Value(DateTime.now()),
          ));
          await (db.delete(db.quotationItems)
                ..where((t) => t.quotationId.equals(qId)))
              .go();
        } else {
          final qNum = await _generateQuotationNumber(db);
          qId = await db.into(db.quotations).insert(
                QuotationsCompanion.insert(
                  quotationNumber: qNum,
                  customerId: Value(_customerId),
                  customerSnapshot: Value(customerSnapshot),
                  issueDate: _issueDate,
                  validUntil: _validUntil,
                  currencyCode: Value(_currencyCode),
                  currencySymbol: Value(_currencySymbol),
                  subtotalMinor: Value(totals.subtotalMinor),
                  discountMinor: Value(totals.discountMinor),
                  discountPercent: Value(_docDiscountPercent),
                  taxMinor: Value(totals.taxMinor),
                  taxPercent: Value(_docTaxPercent),
                  totalMinor: Value(totals.totalMinor),
                  notes: Value(_notesCtrl.text.trim().isEmpty
                      ? null
                      : _notesCtrl.text.trim()),
                  terms: Value(_termsCtrl.text.trim().isEmpty
                      ? null
                      : _termsCtrl.text.trim()),
                  status: Value(status),
                  signaturePath: Value(_signaturePath),
                ),
              );
        }

        for (int i = 0; i < validItems.length; i++) {
          final item = validItems[i];
          await db.into(db.quotationItems).insert(
                QuotationItemsCompanion.insert(
                  quotationId: qId,
                  sortOrder: Value(i),
                  productId: Value(item.productId),
                  description: item.description.trim(),
                  unitType: Value(item.unitType),
                  quantity: Value(item.quantity),
                  unitPriceMinor: Value(item.unitPriceMinor),
                  taxRate: Value(item.taxRate),
                  discountPercent: Value(item.discountPercent),
                  lineTotalMinor: Value(item.lineTotal),
                ),
              );
        }
      });

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final db = ref.read(databaseProvider);
    final totals = _totals;
    return Scaffold(
      appBar:
          AppBar(title: Text(_isEdit ? 'Edit Quotation' : 'New Quotation')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GestureDetector(
              onTap: _pickCustomer,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).dividerColor),
                  borderRadius: BorderRadius.circular(8),
                  color: Theme.of(context).inputDecorationTheme.fillColor,
                ),
                child: Row(children: [
                  Icon(Icons.person_outline,
                      color: AppColors.muted(context), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(
                          _customerName ?? 'Select Customer (optional)',
                          style: TextStyle(
                              color: _customerName != null
                                  ? Theme.of(context).colorScheme.onSurface
                                  : AppColors.muted(context),
                              fontSize: 14))),
                  Icon(Icons.chevron_right,
                      color: AppColors.muted(context), size: 18),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: _DateBox(
                      label: 'Issue Date',
                      date: _issueDate,
                      onTap: () => _pickDate(false))),
              const SizedBox(width: 10),
              Expanded(
                  child: _DateBox(
                      label: 'Valid Until',
                      date: _validUntil,
                      onTap: () => _pickDate(true))),
            ]),
            const SizedBox(height: 20),
            const Text('Line Items',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            const SizedBox(height: 10),
            ..._items.asMap().entries.map((e) => LineItemEditorCard(
                  key: ObjectKey(e.value),
                  item: e.value,
                  index: e.key,
                  currencySymbol: _currencySymbol,
                  onPickProduct: () => showProductPickerSheet(
                    context,
                    db,
                    currencySymbol: _currencySymbol,
                  ),
                  onDelete: _items.length > 1
                      ? () => setState(() => _items.removeAt(e.key))
                      : null,
                  onChange: () => setState(() {}),
                )),
            TextButton.icon(
              onPressed: () => setState(() => _items.add(EditableLineItem(
                  taxRate: _items.isNotEmpty ? _items.last.taxRate : 0.0))),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Line Item'),
            ),
            const SizedBox(height: 14),
            DocumentAdjustmentsSection(
              discountController: _docDiscountCtrl,
              taxController: _docTaxCtrl,
              isDiscountPercent: _isDiscountPercent,
              currencySymbol: _currencySymbol,
              onToggleDiscountType: (isPct) => setState(() {
                _isDiscountPercent = isPct;
                _docDiscountCtrl.text = '0';
              }),
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 20),
            DocumentTotalsCard(totals: totals, symbol: _currencySymbol),
            const SizedBox(height: 20),
            TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
                maxLines: 3,
                minLines: 2),
            const SizedBox(height: 14),
            TextFormField(
                controller: _termsCtrl,
                decoration:
                    const InputDecoration(labelText: 'Terms & Conditions'),
                maxLines: 3,
                minLines: 2),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final path = await Navigator.of(context).push<String>(
                        MaterialPageRoute(
                          builder: (_) =>
                              SignaturePadScreen(existingPath: _signaturePath),
                        ),
                      );
                      if (path != null && mounted) {
                        setState(() => _signaturePath = path);
                      }
                    },
                    icon: Icon(
                      _signaturePath != null
                          ? Icons.check_circle_outline
                          : Icons.draw_outlined,
                      size: 18,
                      color: _signaturePath != null ? AppColors.success : null,
                    ),
                    label: Text(_signaturePath != null
                        ? 'Signature Added'
                        : 'Add Signature'),
                  ),
                ),
                if (_signaturePath != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(Icons.close, color: AppColors.muted(context)),
                    tooltip: 'Remove Signature',
                    onPressed: () => setState(() => _signaturePath = null),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: OutlinedButton(
                      onPressed:
                          _isSaving ? null : () => _save(status: 'draft'),
                      child: const Text('Save Draft'))),
              const SizedBox(width: 10),
              Expanded(
                  child: ElevatedButton(
                      onPressed:
                          _isSaving ? null : () => _save(status: 'sent'),
                      child: Text(_isSaving
                          ? 'Saving...'
                          : (_isEdit ? 'Save' : 'Create Quotation')))),
            ]),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox(
      {required this.label, required this.date, required this.onTap});
  final String label;
  final DateTime date;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(8),
              color: Theme.of(context).inputDecorationTheme.fillColor),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style:
                    TextStyle(fontSize: 11, color: AppColors.muted(context))),
            const SizedBox(height: 2),
            Text(DateFormatter.display(date),
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          ]),
        ));
  }
}

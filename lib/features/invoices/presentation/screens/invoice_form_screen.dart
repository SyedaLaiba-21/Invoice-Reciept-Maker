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

class InvoiceFormScreen extends ConsumerStatefulWidget {
  const InvoiceFormScreen({super.key, this.invoiceId});
  final int? invoiceId;

  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _paymentTermsCtrl = TextEditingController(text: 'Net 30');
  final _docDiscountCtrl = TextEditingController(text: '0');
  final _docTaxCtrl = TextEditingController(text: '0');

  int? _customerId;
  String? _customerName;
  DateTime _issueDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String _currencySymbol = 'Rs.';
  String _currencyCode = 'PKR';
  String? _signaturePath;
  int _existingAmountPaidMinor = 0;
  bool _isDiscountPercent = false;
  final List<EditableLineItem> _items = [];
  bool _isLoading = false;
  bool _isSaving = false;
  bool get _isEdit => widget.invoiceId != null;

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
          _paymentTermsCtrl.text = profiles.first.defaultPaymentTerms;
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
      final existing = await (db.select(db.invoices)
            ..where((t) => t.id.equals(widget.invoiceId!)))
          .getSingleOrNull();
      if (existing == null || !mounted) return;
      final existingItems = await (db.select(db.invoiceItems)
            ..where((t) => t.invoiceId.equals(widget.invoiceId!))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      setState(() {
        _customerId = existing.customerId;
        final snap = existing.customerSnapshot;
        if (snap != null) {
          try {
            final m = jsonDecode(snap) as Map<String, dynamic>;
            _customerName = m['name'] as String?;
          } catch (_) {}
        }
        _issueDate = existing.issueDate;
        _dueDate = existing.dueDate;
        _notesCtrl.text = existing.notes ?? '';
        _instructionsCtrl.text = existing.instructions ?? '';
        _paymentTermsCtrl.text = existing.paymentTerms ?? 'Net 30';
        if (existing.discountPercent > 0) {
          _isDiscountPercent = true;
          _docDiscountCtrl.text = existing.discountPercent.toString();
        } else {
          _isDiscountPercent = false;
          _docDiscountCtrl.text =
              CurrencyFormatter.toDisplayString(existing.discountMinor);
        }
        _docTaxCtrl.text = existing.taxPercent.toString();
        _signaturePath = existing.signaturePath;
        _currencyCode = existing.currencyCode;
        _currencySymbol = existing.currencySymbol;
        _existingAmountPaidMinor = existing.amountPaidMinor;
        _items.clear();
        for (final item in existingItems) {
          _items.add(EditableLineItem(
            productId: item.productId,
            description: item.description,
            unitType: item.unitType,
            quantity: item.quantity,
            unitPriceMinor: item.unitPriceMinor,
            taxRate: item.taxRate,
            discountPercent: item.discountPercent,
          ));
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
    _instructionsCtrl.dispose();
    _paymentTermsCtrl.dispose();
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
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Select Customer',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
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
                    subtitle: c.email != null ? Text(c.email!) : null,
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
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate(bool isDue) async {
    final initial = isDue ? _dueDate : _issueDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isDue) {
          _dueDate = picked;
        } else {
          _issueDate = picked;
        }
      });
    }
  }

  Future<String> _generateInvoiceNumber(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) return 'INV-001';
    final profile = profiles.first;
    final num = profile.nextInvoiceNumber;
    await (db.update(db.businessProfiles)
          ..where((t) => t.id.equals(profile.id)))
        .write(BusinessProfilesCompanion(nextInvoiceNumber: Value(num + 1)));
    return '${profile.invoicePrefix}${num.toString().padLeft(3, '0')}';
  }

  String _deriveStatusOnEdit(String requestedStatus, int totalMinor) {
    if (_existingAmountPaidMinor > 0) {
      if (_existingAmountPaidMinor >= totalMinor) return 'paid';
      return 'partially_paid';
    }
    return requestedStatus;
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
        late int invoiceId;
        if (_isEdit) {
          invoiceId = widget.invoiceId!;
          final derivedStatus = _deriveStatusOnEdit(status, totals.totalMinor);
          await (db.update(db.invoices)
                ..where((t) => t.id.equals(invoiceId)))
              .write(InvoicesCompanion(
            customerId: Value(_customerId),
            customerSnapshot: Value(customerSnapshot),
            issueDate: Value(_issueDate),
            dueDate: Value(_dueDate),
            subtotalMinor: Value(totals.subtotalMinor),
            discountMinor: Value(totals.discountMinor),
            discountPercent: Value(_docDiscountPercent),
            taxMinor: Value(totals.taxMinor),
            taxPercent: Value(_docTaxPercent),
            totalMinor: Value(totals.totalMinor),
            notes: Value(_notesCtrl.text.trim().isEmpty
                ? null
                : _notesCtrl.text.trim()),
            instructions: Value(_instructionsCtrl.text.trim().isEmpty
                ? null
                : _instructionsCtrl.text.trim()),
            paymentTerms: Value(_paymentTermsCtrl.text.trim()),
            status: Value(derivedStatus),
            signaturePath: Value(_signaturePath),
            updatedAt: Value(DateTime.now()),
          ));
          await (db.delete(db.invoiceItems)
                ..where((t) => t.invoiceId.equals(invoiceId)))
              .go();
        } else {
          final invNumber = await _generateInvoiceNumber(db);
          invoiceId = await db.into(db.invoices).insert(
                InvoicesCompanion.insert(
                  invoiceNumber: invNumber,
                  customerId: Value(_customerId),
                  customerSnapshot: Value(customerSnapshot),
                  issueDate: _issueDate,
                  dueDate: _dueDate,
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
                  instructions: Value(_instructionsCtrl.text.trim().isEmpty
                      ? null
                      : _instructionsCtrl.text.trim()),
                  paymentTerms: Value(_paymentTermsCtrl.text.trim()),
                  status: Value(status),
                  signaturePath: Value(_signaturePath),
                ),
              );
        }

        for (int i = 0; i < validItems.length; i++) {
          final item = validItems[i];
          await db.into(db.invoiceItems).insert(
                InvoiceItemsCompanion.insert(
                  invoiceId: invoiceId,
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error saving invoice: $e'),
            backgroundColor: AppColors.error));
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
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Invoice' : 'New Invoice'),
      ),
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
                          fontSize: 14),
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: AppColors.muted(context), size: 18),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: _DateField(
                      label: 'Issue Date',
                      date: _issueDate,
                      onTap: () => _pickDate(false))),
              const SizedBox(width: 10),
              Expanded(
                  child: _DateField(
                      label: 'Due Date',
                      date: _dueDate,
                      onTap: () => _pickDate(true))),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _paymentTermsCtrl,
              decoration: const InputDecoration(labelText: 'Payment Terms'),
            ),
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
              minLines: 2,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _instructionsCtrl,
              decoration:
                  const InputDecoration(labelText: 'Payment Instructions'),
              maxLines: 2,
            ),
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
                  child: const Text('Save Draft'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed:
                      _isSaving ? null : () => _save(status: 'unpaid'),
                  child: Text(_isSaving
                      ? 'Saving...'
                      : (_isEdit ? 'Save' : 'Create Invoice')),
                ),
              ),
            ]),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField(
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
          color: Theme.of(context).inputDecorationTheme.fillColor,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    TextStyle(fontSize: 11, color: AppColors.muted(context))),
            const SizedBox(height: 2),
            Text(DateFormatter.display(date),
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

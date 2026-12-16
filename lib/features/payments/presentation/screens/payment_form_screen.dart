import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../shared/enums/payment_method.dart';

class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({super.key, this.invoiceId});
  final int? invoiceId;

  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  int? _customerId;
  String? _customerName;
  int? _invoiceId;
  String? _invoiceNumber;
  int _invoiceRemainingMinor = 0;
  DateTime _paymentDate = DateTime.now();
  PaymentMethod _method = PaymentMethod.cash;
  bool _isSaving = false;
  String _currencySymbol = 'Rs.';

  @override
  void initState() {
    super.initState();
    _loadProfile();
    if (widget.invoiceId != null) {
      _invoiceId = widget.invoiceId;
      _loadInvoice(widget.invoiceId!);
    }
  }

  Future<void> _loadProfile() async {
    final db = ref.read(databaseProvider);
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isNotEmpty && mounted) {
      setState(() => _currencySymbol = profiles.first.currencySymbol);
    }
  }

  Future<void> _loadInvoice(int invoiceId) async {
    final db = ref.read(databaseProvider);
    final inv = await (db.select(db.invoices)
          ..where((t) => t.id.equals(invoiceId)))
        .getSingleOrNull();
    if (inv == null || !mounted) return;
    String? customerName;
    if (inv.customerId != null) {
      final cust = await (db.select(db.customers)
            ..where((t) => t.id.equals(inv.customerId!)))
          .getSingleOrNull();
      customerName = cust?.name;
    }
    if (!mounted) return;
    final remaining = inv.totalMinor - inv.amountPaidMinor;
    setState(() {
      _invoiceId = inv.id;
      _invoiceNumber = inv.invoiceNumber;
      _invoiceRemainingMinor = remaining > 0 ? remaining : 0;
      _currencySymbol = inv.currencySymbol;
      if (inv.customerId != null) {
        _customerId = inv.customerId;
        _customerName = customerName;
      }
      _amountCtrl.text =
          CurrencyFormatter.toDisplayString(_invoiceRemainingMinor);
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _referenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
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
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Select Customer',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const Divider(height: 1),
            ListTile(
              title: Text('Walk-in / None',
                  style: TextStyle(color: AppColors.muted(context))),
              onTap: () {
                setState(() {
                  _customerId = null;
                  _customerName = null;
                });
                Navigator.of(ctx).pop();
              },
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
                    subtitle: c.phone != null ? Text(c.phone!) : null,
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

  Future<void> _pickInvoice() async {
    final db = ref.read(databaseProvider);
    var query = db.select(db.invoices)
      ..where((t) =>
          t.status.isNotIn(['paid', 'cancelled']) &
          (_customerId != null
              ? t.customerId.equals(_customerId!)
              : const Constant(true)))
      ..orderBy([(t) => OrderingTerm.desc(t.issueDate)]);
    final invoices = await query.get();
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Link Invoice (Optional)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const Divider(height: 1),
            ListTile(
              title: Text('Standalone / Advance Payment',
                  style: TextStyle(color: AppColors.muted(context))),
              onTap: () {
                setState(() {
                  _invoiceId = null;
                  _invoiceNumber = null;
                  _invoiceRemainingMinor = 0;
                });
                Navigator.of(ctx).pop();
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: invoices.isEmpty
                  ? Center(
                      child: Text('No unpaid invoices found',
                          style: TextStyle(color: AppColors.muted(context))),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      itemCount: invoices.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final inv = invoices[i];
                        final rem = inv.totalMinor - inv.amountPaidMinor;
                        return ListTile(
                          title: Text(inv.invoiceNumber,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              'Remaining: ${CurrencyFormatter.format(rem > 0 ? rem : 0, symbol: inv.currencySymbol)}'),
                          trailing: Text(
                            CurrencyFormatter.format(inv.totalMinor,
                                symbol: inv.currencySymbol),
                            style: const TextStyle(
                                fontFeatures: [FontFeature.tabularFigures()]),
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _loadInvoice(inv.id);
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: _paymentDate,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035));
    if (picked != null && mounted) setState(() => _paymentDate = picked);
  }

  Future<String> _generatePaymentNumber(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) return 'RCP-001';
    final profile = profiles.first;
    final num = profile.nextReceiptNumber;
    await (db.update(db.businessProfiles)
          ..where((t) => t.id.equals(profile.id)))
        .write(BusinessProfilesCompanion(nextReceiptNumber: Value(num + 1)));
    return '${profile.receiptPrefix}${num.toString().padLeft(3, '0')}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final db = ref.read(databaseProvider);
      final amountMinor =
          CurrencyFormatter.toMinor(double.tryParse(_amountCtrl.text) ?? 0.0);
      if (amountMinor <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Amount must be greater than 0')));
        return;
      }
      // Warn if overpayment
      if (_invoiceId != null &&
          _invoiceRemainingMinor > 0 &&
          amountMinor > _invoiceRemainingMinor) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Overpayment'),
            content: Text(
                'The payment amount exceeds the remaining balance of ${CurrencyFormatter.format(_invoiceRemainingMinor, symbol: _currencySymbol)}. Record as advance payment?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Record Anyway')),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }

      await db.transaction(() async {
        final paymentNumber = await _generatePaymentNumber(db);
        final notesText = _notesCtrl.text.trim().isEmpty
            ? null
            : _notesCtrl.text.trim();
        final paymentId = await db.into(db.payments).insert(
              PaymentsCompanion.insert(
                paymentNumber: paymentNumber,
                customerId: Value(_customerId),
                invoiceId: Value(_invoiceId),
                paymentDate: _paymentDate,
                amountMinor: amountMinor,
                method: Value(_method.dbValue),
                referenceNumber: Value(_referenceCtrl.text.trim().isEmpty
                    ? null
                    : _referenceCtrl.text.trim()),
                notes: Value(notesText),
              ),
            );

        int remainingBalance = 0;
        if (_invoiceId != null) {
          final inv = await (db.select(db.invoices)
                ..where((t) => t.id.equals(_invoiceId!)))
              .getSingleOrNull();
          if (inv != null) {
            final newPaid = inv.amountPaidMinor + amountMinor;
            final String newStatus;
            if (newPaid >= inv.totalMinor) {
              newStatus = 'paid';
            } else if (newPaid > 0) {
              newStatus = 'partially_paid';
            } else {
              newStatus = 'unpaid';
            }
            await (db.update(db.invoices)
                  ..where((t) => t.id.equals(_invoiceId!)))
                .write(
              InvoicesCompanion(
                amountPaidMinor: Value(newPaid),
                status: Value(newStatus),
                updatedAt: Value(DateTime.now()),
              ),
            );
            remainingBalance = inv.totalMinor - newPaid;
            if (remainingBalance < 0) remainingBalance = 0;
          }
        }

        // Always create a corresponding Receipt for every payment
        await db.into(db.receipts).insert(
              ReceiptsCompanion.insert(
                receiptNumber: paymentNumber,
                paymentId: paymentId,
                customerId: Value(_customerId),
                receiptDate: _paymentDate,
                amountMinor: amountMinor,
                remainingBalanceMinor: Value(remainingBalance),
                notes: Value(notesText),
              ),
            );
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
    return Scaffold(
      appBar: AppBar(title: const Text('Record Payment')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Customer selector
            GestureDetector(
              onTap: widget.invoiceId == null ? _pickCustomer : null,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(8),
                    color: Theme.of(context).inputDecorationTheme.fillColor),
                child: Row(children: [
                  Icon(Icons.person_outline,
                      color: AppColors.muted(context), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Customer',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.muted(context))),
                        Text(
                          _customerName ?? 'Select Customer (optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: _customerName != null
                                ? null
                                : AppColors.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.invoiceId == null)
                    Icon(Icons.chevron_right,
                        color: AppColors.muted(context), size: 18),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            // Invoice selector
            GestureDetector(
              onTap: widget.invoiceId == null ? _pickInvoice : null,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: _invoiceNumber != null
                        ? AppColors.duskBlue.withAlpha(20)
                        : Theme.of(context).inputDecorationTheme.fillColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: _invoiceNumber != null
                            ? AppColors.duskBlue.withAlpha(60)
                            : Theme.of(context).dividerColor)),
                child: Row(children: [
                  const Icon(Icons.receipt_outlined,
                      color: AppColors.duskBlue, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Linked Invoice',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.muted(context))),
                        Text(
                          _invoiceNumber ?? 'Standalone / Advance Payment',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        if (_invoiceNumber != null)
                          Text(
                            'Remaining: ${CurrencyFormatter.format(_invoiceRemainingMinor, symbol: _currencySymbol)}',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted(context),
                                fontFeatures: [FontFeature.tabularFigures()]),
                          ),
                      ],
                    ),
                  ),
                  if (widget.invoiceId == null)
                    Icon(Icons.chevron_right,
                        color: AppColors.muted(context), size: 18),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(8),
                    color: Theme.of(context).inputDecorationTheme.fillColor),
                child: Row(children: [
                  Icon(Icons.calendar_today_outlined,
                      color: AppColors.muted(context), size: 18),
                  const SizedBox(width: 10),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Payment Date',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.muted(context))),
                        Text(DateFormatter.display(_paymentDate),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w500)),
                      ]),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountCtrl,
              decoration: InputDecoration(
                  labelText: 'Amount *', prefixText: '$_currencySymbol '),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) => Validators.positiveNumber(v, 'Amount'),
            ),
            const SizedBox(height: 14),
            Text('Payment Method',
                style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: AppColors.muted(context))),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: PaymentMethod.values
                  .map((m) => ChoiceChip(
                        label: Text(m.displayName,
                            style: const TextStyle(fontSize: 12)),
                        selected: _method == m,
                        onSelected: (_) => setState(() => _method = m),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextFormField(
                controller: _referenceCtrl,
                decoration: const InputDecoration(
                    labelText: 'Reference Number (optional)')),
            const SizedBox(height: 14),
            TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
                maxLines: 3,
                minLines: 2),
            const SizedBox(height: 28),
            AppButton(
                label: 'Record Payment', isLoading: _isSaving, onPressed: _save),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

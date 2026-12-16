import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/settings_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';

class BusinessProfileSetupScreen extends ConsumerStatefulWidget {
  const BusinessProfileSetupScreen({super.key, this.isEdit = false});
  final bool isEdit;

  @override
  ConsumerState<BusinessProfileSetupScreen> createState() => _BusinessProfileSetupScreenState();
}

class _BusinessProfileSetupScreenState extends ConsumerState<BusinessProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _taxRegCtrl = TextEditingController();
  final _taxRateCtrl = TextEditingController(text: '0');
  final _invoicePrefixCtrl = TextEditingController(text: 'INV-');
  final _quotationPrefixCtrl = TextEditingController(text: 'QUO-');
  final _receiptPrefixCtrl = TextEditingController(text: 'RCP-');
  String? _logoPath;
  bool _isLoading = false;
  int? _profileId;
  String _currencyCode = 'PKR';
  String _currencySymbol = 'Rs.';

  static const _currencies = <String, String>{
    'PKR': 'Rs.',
    'USD': '\$',
    'GBP': '£',
    'AED': 'AED',
    'SAR': 'SAR',
    'EUR': 'EUR',
    'INR': 'INR',
  };

  @override
  void initState() {
    super.initState();
    if (widget.isEdit) _loadExisting();
  }

  Future<void> _loadExisting() async {
    final db = ref.read(databaseProvider);
    final profiles = await db.select(db.businessProfiles).get();
    if (profiles.isEmpty) return;
    final p = profiles.first;
    _profileId = p.id;
    _businessNameCtrl.text = p.businessName;
    _ownerNameCtrl.text = p.ownerName;
    _phoneCtrl.text = p.phone ?? '';
    _emailCtrl.text = p.email ?? '';
    _addressCtrl.text = p.address ?? '';
    _taxRegCtrl.text = p.taxRegNumber ?? '';
    _taxRateCtrl.text = p.defaultTaxRate.toString();
    _invoicePrefixCtrl.text = p.invoicePrefix;
    _quotationPrefixCtrl.text = p.quotationPrefix;
    _receiptPrefixCtrl.text = p.receiptPrefix;
    setState(() {
      _logoPath = p.logoPath;
      _currencyCode = _currencies.containsKey(p.currencyCode)
          ? p.currencyCode
          : 'PKR';
      _currencySymbol = _currencies[_currencyCode] ?? p.currencySymbol;
    });
  }

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _taxRegCtrl.dispose();
    _taxRateCtrl.dispose();
    _invoicePrefixCtrl.dispose();
    _quotationPrefixCtrl.dispose();
    _receiptPrefixCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final path = await ImageUtils.pickAndSaveLogo();
    if (path != null && mounted) setState(() => _logoPath = path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final db = ref.read(databaseProvider);
      final companion = BusinessProfilesCompanion(
        businessName: Value(_businessNameCtrl.text.trim()),
        ownerName: Value(_ownerNameCtrl.text.trim()),
        phone: Value(_phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim()),
        email: Value(_emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim()),
        address: Value(_addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim()),
        taxRegNumber: Value(_taxRegCtrl.text.trim().isEmpty ? null : _taxRegCtrl.text.trim()),
        logoPath: Value(_logoPath),
        currencyCode: Value(_currencyCode),
        currencySymbol: Value(_currencySymbol),
        defaultTaxRate: Value(double.tryParse(_taxRateCtrl.text) ?? 0.0),
        invoicePrefix: Value(_invoicePrefixCtrl.text.trim().isEmpty ? 'INV-' : _invoicePrefixCtrl.text.trim()),
        quotationPrefix: Value(_quotationPrefixCtrl.text.trim().isEmpty ? 'QUO-' : _quotationPrefixCtrl.text.trim()),
        receiptPrefix: Value(_receiptPrefixCtrl.text.trim().isEmpty ? 'RCP-' : _receiptPrefixCtrl.text.trim()),
        updatedAt: Value(DateTime.now()),
      );

      if (_profileId != null) {
        await (db.update(db.businessProfiles)..where((t) => t.id.equals(_profileId!)))
            .write(companion);
      } else {
        await db.into(db.businessProfiles).insert(companion);
      }

      final settings = ref.read(settingsServiceProvider);
      await settings.setBool(SettingsKeys.isOnboardingDone, true);

      if (!mounted) return;
      if (widget.isEdit) {
        context.pop();
      } else {
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving profile: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Business Profile' : 'Set Up Your Business'),
        backgroundColor: widget.isEdit ? null : AppColors.prussianBlue,
        foregroundColor: widget.isEdit ? null : AppColors.alabaster,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!widget.isEdit)
              Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: Text(
                  'Tell us about your business. You can update this anytime in Settings.',
                  style: TextStyle(color: AppColors.muted(context), fontSize: 14),
                ),
              ),
            // Logo
            Center(
              child: GestureDetector(
                onTap: _pickLogo,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.muted(context).withAlpha(40),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.muted(context).withAlpha(80)),
                  ),
                  child: _logoPath != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.file(File(_logoPath!), fit: BoxFit.cover),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined, color: AppColors.muted(context), size: 28),
                            SizedBox(height: 4),
                            Text('Add Logo', style: TextStyle(color: AppColors.muted(context), fontSize: 11)),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _businessNameCtrl,
              decoration: const InputDecoration(labelText: 'Business Name *'),
              validator: (v) => Validators.required(v, 'Business name'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _ownerNameCtrl,
              decoration: const InputDecoration(labelText: 'Owner Name *'),
              validator: (v) => Validators.required(v, 'Owner name'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(labelText: 'Phone'),
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailCtrl,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(labelText: 'Address'),
              maxLines: 3,
              minLines: 2,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _taxRegCtrl,
              decoration: const InputDecoration(labelText: 'Tax Registration Number (NTN/STRN)'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _currencyCode,
              decoration: const InputDecoration(labelText: 'Default Currency'),
              items: _currencies.entries
                  .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Text('${e.key} (${e.value})'),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _currencyCode = v;
                  _currencySymbol = _currencies[v] ?? 'Rs.';
                });
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _taxRateCtrl,
              decoration: const InputDecoration(labelText: 'Default Tax Rate (%)', suffixText: '%'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: Validators.taxRate,
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(0, 20, 0, 8),
              child: Text('Document Prefixes', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _invoicePrefixCtrl,
                    decoration: const InputDecoration(labelText: 'Invoice'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _quotationPrefixCtrl,
                    decoration: const InputDecoration(labelText: 'Quotation'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _receiptPrefixCtrl,
                    decoration: const InputDecoration(labelText: 'Receipt'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            AppButton(
              label: widget.isEdit ? 'Save Changes' : 'Continue',
              isLoading: _isLoading,
              onPressed: _save,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.customerId});
  final int? customerId;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isLoading = false;

  bool get _isEdit => widget.customerId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final c = await (db.select(db.customers)..where((t) => t.id.equals(widget.customerId!))).getSingleOrNull();
    if (c == null || !mounted) return;
    _nameCtrl.text = c.name;
    _emailCtrl.text = c.email ?? '';
    _phoneCtrl.text = c.phone ?? '';
    _addressCtrl.text = c.address ?? '';
    _taxCtrl.text = c.taxRegNumber ?? '';
    _notesCtrl.text = c.notes ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _emailCtrl.dispose(); _phoneCtrl.dispose();
    _addressCtrl.dispose(); _taxCtrl.dispose(); _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final db = ref.read(databaseProvider);
      final companion = CustomersCompanion(
        name: Value(_nameCtrl.text.trim()),
        email: Value(_emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim()),
        phone: Value(_phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim()),
        address: Value(_addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim()),
        taxRegNumber: Value(_taxCtrl.text.trim().isEmpty ? null : _taxCtrl.text.trim()),
        notes: Value(_notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim()),
        updatedAt: Value(DateTime.now()),
      );
      if (_isEdit) {
        await (db.update(db.customers)..where((t) => t.id.equals(widget.customerId!))).write(companion);
      } else {
        await db.into(db.customers).insert(companion);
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
      appBar: AppBar(title: Text(_isEdit ? 'Edit Customer' : 'New Customer')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name *'), validator: (v) => Validators.required(v, 'Name'), textCapitalization: TextCapitalization.words),
            const SizedBox(height: 14),
            TextFormField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone, validator: Validators.phone),
            const SizedBox(height: 14),
            TextFormField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress, validator: Validators.email),
            const SizedBox(height: 14),
            TextFormField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address'), maxLines: 3, minLines: 2),
            const SizedBox(height: 14),
            TextFormField(controller: _taxCtrl, decoration: const InputDecoration(labelText: 'Tax Reg. Number')),
            const SizedBox(height: 14),
            TextFormField(controller: _notesCtrl, decoration: const InputDecoration(labelText: 'Notes'), maxLines: 3, minLines: 2),
            const SizedBox(height: 28),
            AppButton(label: _isEdit ? 'Save Changes' : 'Add Customer', isLoading: _isLoading, onPressed: _save),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

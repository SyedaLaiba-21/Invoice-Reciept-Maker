import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:signature/signature.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/image_utils.dart';

class SignaturePadScreen extends StatefulWidget {
  const SignaturePadScreen({super.key, this.existingPath});
  final String? existingPath;

  @override
  State<SignaturePadScreen> createState() => _SignaturePadScreenState();
}

class _SignaturePadScreenState extends State<SignaturePadScreen> {
  late SignatureController _controller;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = SignatureController(
      penStrokeWidth: 2.5,
      penColor: AppColors.inkBlack,
      exportBackgroundColor: Colors.white,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_controller.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please draw your signature first')));
      return;
    }
    setState(() => _isSaving = true);
    try {
      final Uint8List? bytes = await _controller.toPngBytes(height: 200, width: 600);
      if (bytes == null || !mounted) return;
      final path = await ImageUtils.saveSignature(bytes);
      if (!mounted) return;
      Navigator.of(context).pop(path);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving: $e'), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Digital Signature'),
        actions: [
          TextButton(onPressed: () => _controller.clear(), child: const Text('Clear')),
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? '...' : 'Save', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Draw your signature in the box below', style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.textMuted.withAlpha(100)),
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.white,
                ),
                child: Signature(
                  controller: _controller,
                  width: double.infinity,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _controller.clear(), child: const Text('Clear'))),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: _isSaving ? null : _save, child: Text(_isSaving ? 'Saving...' : 'Save Signature'))),
            ]),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

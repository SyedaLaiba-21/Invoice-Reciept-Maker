import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/backup_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/confirm_dialog.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});
  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState
    extends ConsumerState<BackupRestoreScreen> {
  bool _isExporting = false;
  bool _isImporting = false;
  String? _status;
  bool _isSuccess = false;

  Future<void> _export() async {
    setState(() {
      _isExporting = true;
      _status = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final bytes = await BackupService.exportBackupBytes(db);
      final dir = await getTemporaryDirectory();
      final filename =
          'invoicepro_backup_${DateFormatter.iso(DateTime.now())}${AppConstants.backupFileExtension}';
      final file = File(p.join(dir.path, filename));
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)],
          subject: 'InvoicePro Backup');
      if (mounted) {
        setState(() {
          _isSuccess = true;
          _status = 'Backup exported successfully!';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSuccess = false;
          _status = 'Export failed: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _import() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) return;

    final ok = await showConfirmDialog(
      context,
      title: 'Restore Backup',
      message:
          'This will OVERWRITE all current data with the backup. This cannot be undone.\n\nContinue?',
      isDestructive: true,
      confirmLabel: 'Restore',
    );
    if (!ok || !mounted) return;

    setState(() {
      _isImporting = true;
      _status = null;
    });
    try {
      final picked = result.files.first;
      final bytes = picked.bytes ??
          (picked.path != null
              ? await File(picked.path!).readAsBytes()
              : throw Exception('Unable to read selected backup file'));
      final db = ref.read(databaseProvider);
      await BackupService.importBackupBytes(db, bytes);

      if (mounted) {
        setState(() {
          _isSuccess = true;
          _status = 'Backup restored successfully!';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSuccess = false;
          _status = 'Restore failed: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.duskBlue.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: AppColors.duskBlue.withAlpha(60)),
            ),
            child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.info_outline,
                        color: AppColors.duskBlue, size: 18),
                    SizedBox(width: 8),
                    Text('About Backups',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.duskBlue)),
                  ]),
                  SizedBox(height: 8),
                  Text(
                      'Backups include all your business data: customers, products, invoices, quotations, payments, and settings.',
                      style: TextStyle(fontSize: 13, height: 1.5)),
                ]),
          ),
          const SizedBox(height: 32),
          const Text('Export Backup',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          Text(
              'Create a complete backup of all your data and save or share it.',
              style: TextStyle(
                  fontSize: 13, color: AppColors.muted(context))),
          const SizedBox(height: 16),
          AppButton(
            label: 'Export Backup',
            icon: Icons.backup_outlined,
            isLoading: _isExporting,
            onPressed: _export,
          ),
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 32),
          const Text('Restore Backup',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          Text(
              'Restore from a previous backup file. All current data will be replaced.',
              style: TextStyle(
                  fontSize: 13, color: AppColors.muted(context))),
          const SizedBox(height: 16),
          AppButton(
            label: 'Choose Backup File',
            icon: Icons.upload_file_outlined,
            isLoading: _isImporting,
            onPressed: _import,
          ),
          if (_status != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isSuccess
                    ? AppColors.success.withAlpha(20)
                    : AppColors.error.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: _isSuccess
                        ? AppColors.success.withAlpha(60)
                        : AppColors.error.withAlpha(60)),
              ),
              child: Text(
                _status!,
                style: TextStyle(
                    color: _isSuccess
                        ? AppColors.success
                        : AppColors.error,
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

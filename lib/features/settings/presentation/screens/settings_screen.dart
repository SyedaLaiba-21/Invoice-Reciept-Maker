import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/settings_service.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/section_header.dart';

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier(ref.watch(settingsServiceProvider));
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final SettingsService _settings;
  ThemeModeNotifier(this._settings) : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    final v = await _settings.get(SettingsKeys.themeMode);
    if (!mounted) return;
    if (v == 'light') state = ThemeMode.light;
    else if (v == 'dark') state = ThemeMode.dark;
    else state = ThemeMode.system;
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final key = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.dark
            ? 'dark'
            : 'system';
    await _settings.set(SettingsKeys.themeMode, key);
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const SectionHeader(title: 'Business'),
          ListTile(
            leading: const Icon(Icons.business_outlined,
                color: AppColors.duskBlue),
            title: const Text('Business Profile',
                style: TextStyle(fontSize: 14)),
            subtitle: Text('Name, logo, tax ID, prefixes',
                style: TextStyle(
                    fontSize: 12, color: AppColors.muted(context))),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/settings/business-profile'),
          ),
          const Divider(height: 1),
          const SectionHeader(title: 'Appearance'),
          ListTile(
            leading: const Icon(Icons.palette_outlined,
                color: AppColors.duskBlue),
            title: const Text('Theme',
                style: TextStyle(fontSize: 14)),
            trailing: DropdownButton<ThemeMode>(
              value: themeMode,
              underline: const SizedBox(),
              onChanged: (m) =>
                  ref.read(themeModeProvider.notifier).setMode(m!),
              items: const [
                DropdownMenuItem(
                    value: ThemeMode.system, child: Text('System')),
                DropdownMenuItem(
                    value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(
                    value: ThemeMode.dark, child: Text('Dark')),
              ],
            ),
          ),
          const Divider(height: 1),
          const SectionHeader(title: 'Directory'),
          ListTile(
            leading: const Icon(Icons.people_outline,
                color: AppColors.duskBlue),
            title: const Text('Customers',
                style: TextStyle(fontSize: 14)),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/home/customers'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined,
                color: AppColors.duskBlue),
            title: const Text('Products & Services',
                style: TextStyle(fontSize: 14)),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/home/products'),
          ),
          const Divider(height: 1),
          const SectionHeader(title: 'Finance'),
          ListTile(
            leading: const Icon(Icons.payments_outlined,
                color: AppColors.duskBlue),
            title: const Text('Payments',
                style: TextStyle(fontSize: 14)),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/home/payments'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.receipt_outlined,
                color: AppColors.duskBlue),
            title: const Text('Receipts',
                style: TextStyle(fontSize: 14)),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/home/receipts'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.bar_chart_outlined,
                color: AppColors.duskBlue),
            title: const Text('Reports',
                style: TextStyle(fontSize: 14)),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/home/reports'),
          ),
          const Divider(height: 1),
          const SectionHeader(title: 'Data'),
          ListTile(
            leading: const Icon(Icons.backup_outlined,
                color: AppColors.duskBlue),
            title: const Text('Backup & Restore',
                style: TextStyle(fontSize: 14)),
            subtitle: Text('Export or import all data',
                style: TextStyle(
                    fontSize: 12, color: AppColors.muted(context))),
            trailing: Icon(Icons.chevron_right,
                color: AppColors.muted(context), size: 20),
            onTap: () => context.go('/settings/backup-restore'),
          ),
          const Divider(height: 1),
          const SectionHeader(title: 'Danger Zone'),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined,
                color: AppColors.error),
            title: const Text('Reset All Data',
                style: TextStyle(fontSize: 14, color: AppColors.error)),
            subtitle: Text(
                'Permanently delete all invoices, customers, and settings',
                style: TextStyle(
                    fontSize: 12, color: AppColors.muted(context))),
            onTap: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Reset All Data',
                message:
                    'This will permanently delete ALL data including invoices, customers, products, payments, and settings.\n\nAre you absolutely sure?',
                isDestructive: true,
                confirmLabel: 'Delete Everything',
              );
              if (ok && context.mounted) {
                final db = ref.read(databaseProvider);
                await db.transaction(() async {
                  await db.delete(db.invoiceItems).go();
                  await db.delete(db.invoices).go();
                  await db.delete(db.quotationItems).go();
                  await db.delete(db.quotations).go();
                  await db.delete(db.receipts).go();
                  await db.delete(db.payments).go();
                  await db.delete(db.products).go();
                  await db.delete(db.customers).go();
                  await db.delete(db.businessProfiles).go();
                  await db.delete(db.appSettings).go();
                });
                final settings = ref.read(settingsServiceProvider);
                await settings.setBool(
                    SettingsKeys.isOnboardingDone, false);
                if (context.mounted) context.go('/welcome');
              }
            },
          ),
          const SizedBox(height: 40),
          Center(
              child: Text('InvoicePro',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.muted(context)))),
          Center(
              child: Text('v1.0.0 • Offline First',
                  style: TextStyle(
                      fontSize: 11, color: AppColors.muted(context)))),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

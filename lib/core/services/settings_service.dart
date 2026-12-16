// lib/core/services/settings_service.dart
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';

class SettingsService {
  final AppDatabase _db;
  SettingsService(this._db);

  Future<String?> get(String key) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  /// Saves a setting. If the key already exists, its value is updated.
  ///
  /// The conflict target must be the `key` column (which is UNIQUE), not the
  /// default primary key `id`. Using insertOnConflictUpdate() targets `id`,
  /// which caused "UNIQUE constraint failed: app_settings.key".
  Future<void> set(String key, String value) async {
    final now = DateTime.now();
    await _db.into(_db.appSettings).insert(
          AppSettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: Value(now),
          ),
          onConflict: DoUpdate(
            (old) => AppSettingsCompanion(
              value: Value(value),
              updatedAt: Value(now),
            ),
            target: [_db.appSettings.key],
          ),
        );
  }

  Future<bool> getBool(String key, {bool defaultValue = false}) async {
    final v = await get(key);
    if (v == null) return defaultValue;
    return v == 'true';
  }

  Future<void> setBool(String key, bool value) => set(key, value.toString());
}

final settingsServiceProvider = Provider<SettingsService>(
  (ref) => SettingsService(ref.watch(databaseProvider)),
);

// Key constants
class SettingsKeys {
  static const isOnboardingDone = 'onboarding_done';
  static const themeMode = 'theme_mode'; // light | dark | system
  static const currencyCode = 'currency_code';
  static const currencySymbol = 'currency_symbol';
}
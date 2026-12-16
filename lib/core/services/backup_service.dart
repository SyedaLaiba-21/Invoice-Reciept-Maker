// lib/core/services/backup_service.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../database/app_database.dart';

class BackupService {
  /// Exports the entire database and referenced media assets into a self-contained
  /// ZIP archive with a versioned MD5 manifest.
  static Future<Uint8List> exportBackupBytes(AppDatabase db) async {
    final profiles = await db.select(db.businessProfiles).get();
    final customers = await db.select(db.customers).get();
    final products = await db.select(db.products).get();
    final quotations = await db.select(db.quotations).get();
    final quotationItems = await db.select(db.quotationItems).get();
    final invoices = await db.select(db.invoices).get();
    final invoiceItems = await db.select(db.invoiceItems).get();
    final payments = await db.select(db.payments).get();
    final receipts = await db.select(db.receipts).get();
    final settings = await db.select(db.appSettings).get();

    final data = <String, dynamic>{
      'version': AppConstants.backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'businessProfiles': profiles.map((e) => e.toJson()).toList(),
      'customers': customers.map((e) => e.toJson()).toList(),
      'products': products.map((e) => e.toJson()).toList(),
      'quotations': quotations.map((e) => e.toJson()).toList(),
      'quotationItems': quotationItems.map((e) => e.toJson()).toList(),
      'invoices': invoices.map((e) => e.toJson()).toList(),
      'invoiceItems': invoiceItems.map((e) => e.toJson()).toList(),
      'payments': payments.map((e) => e.toJson()).toList(),
      'receipts': receipts.map((e) => e.toJson()).toList(),
      'settings': settings.map((e) => e.toJson()).toList(),
    };

    final jsonStr = jsonEncode(data);
    final jsonBytes = utf8.encode(jsonStr);
    final checksum = md5.convert(jsonBytes).toString();
    final manifestBytes = utf8.encode(jsonEncode({
      'checksum': checksum,
      'version': AppConstants.backupVersion,
    }));

    final archive = Archive();
    archive.addFile(ArchiveFile('data.json', jsonBytes.length, jsonBytes));
    archive.addFile(
        ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));

    // Bundle referenced logo & signature images cleanly without duplicates.
    final imagePaths = <String>{
      for (final bp in profiles)
        if (bp.logoPath != null && bp.logoPath!.isNotEmpty) bp.logoPath!,
      for (final inv in invoices)
        if (inv.signaturePath != null && inv.signaturePath!.isNotEmpty)
          inv.signaturePath!,
      for (final q in quotations)
        if (q.signaturePath != null && q.signaturePath!.isNotEmpty)
          q.signaturePath!,
    };

    for (final path in imagePaths) {
      final f = File(path);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        final entryName = 'images/${p.basename(path)}';
        archive.addFile(ArchiveFile(entryName, bytes.length, bytes));
      }
    }

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw Exception('Failed to encode backup archive');
    }
    return Uint8List.fromList(encoded);
  }

  /// Validates and atomically restores a backup ZIP archive into [db].
  /// Any validation or database failure rolls back cleanly without modifying existing data.
  static Future<void> importBackupBytes(
    AppDatabase db,
    Uint8List zipBytes, {
    String? imagesDirPath,
  }) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw Exception('Invalid backup archive format: $e');
    }

    ArchiveFile? dataFile;
    ArchiveFile? manifestFile;
    final imageEntries = <String, List<int>>{};

    for (final f in archive.files) {
      if (!f.isFile) continue;
      if (f.name == 'data.json') {
        dataFile = f;
      } else if (f.name == 'manifest.json') {
        manifestFile = f;
      } else if (f.name.startsWith('images/')) {
        imageEntries[p.basename(f.name)] = f.content as List<int>;
      }
    }

    if (dataFile == null || manifestFile == null) {
      throw Exception('Invalid backup file: missing data or manifest');
    }

    final jsonBytes = dataFile.content as List<int>;
    final jsonStr = utf8.decode(jsonBytes);
    final manifest =
        jsonDecode(utf8.decode(manifestFile.content as List<int>))
            as Map<String, dynamic>;

    final version = manifest['version'];
    if (version is! int || version != AppConstants.backupVersion) {
      throw Exception('Unsupported backup schema version: $version');
    }

    final expectedChecksum = manifest['checksum'] as String?;
    final actualChecksum = md5.convert(jsonBytes).toString();
    if (expectedChecksum == null || expectedChecksum != actualChecksum) {
      throw Exception('Backup file is corrupted (checksum mismatch)');
    }

    final data = jsonDecode(jsonStr) as Map<String, dynamic>;
    const requiredKeys = [
      'businessProfiles',
      'customers',
      'products',
      'quotations',
      'quotationItems',
      'invoices',
      'invoiceItems',
      'payments',
      'receipts',
      'settings',
    ];
    for (final key in requiredKeys) {
      if (data[key] is! List) {
        throw Exception('Backup missing required section: $key');
      }
    }

    // Restore bundled images into app documents/images if requested
    final restoredImagePaths = <String, String>{};
    if (imageEntries.isNotEmpty) {
      final targetDirPath = imagesDirPath ??
          p.join((await getApplicationDocumentsDirectory()).path, 'images');
      final dir = Directory(targetDirPath);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      for (final entry in imageEntries.entries) {
        final destFile = File(p.join(dir.path, entry.key));
        await destFile.writeAsBytes(entry.value);
        restoredImagePaths[entry.key] = destFile.path;
      }
    }

    String? remapImage(String? originalPath) {
      if (originalPath == null || originalPath.isEmpty) return null;
      final name = p.basename(originalPath);
      return restoredImagePaths[name] ?? originalPath;
    }

    await db.transaction(() async {
      // Delete in FK-safe child-before-parent order
      await db.delete(db.receipts).go();
      await db.delete(db.payments).go();
      await db.delete(db.invoiceItems).go();
      await db.delete(db.invoices).go();
      await db.delete(db.quotationItems).go();
      await db.delete(db.quotations).go();
      await db.delete(db.products).go();
      await db.delete(db.customers).go();
      await db.delete(db.businessProfiles).go();
      await db.delete(db.appSettings).go();

      // Insert in FK-safe parent-before-child order using Drift's generated fromJson
      for (final raw in (data['businessProfiles'] as List)) {
        final map = Map<String, dynamic>.from(raw as Map);
        map['logoPath'] = remapImage(map['logoPath'] as String?);
        await db
            .into(db.businessProfiles)
            .insert(BusinessProfile.fromJson(map));
      }

      for (final raw in (data['customers'] as List)) {
        await db.into(db.customers).insert(
            Customer.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['products'] as List)) {
        await db.into(db.products).insert(
            Product.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['quotations'] as List)) {
        final map = Map<String, dynamic>.from(raw as Map);
        map['signaturePath'] = remapImage(map['signaturePath'] as String?);
        await db.into(db.quotations).insert(Quotation.fromJson(map));
      }

      for (final raw in (data['quotationItems'] as List)) {
        await db.into(db.quotationItems).insert(
            QuotationItem.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['invoices'] as List)) {
        final map = Map<String, dynamic>.from(raw as Map);
        map['signaturePath'] = remapImage(map['signaturePath'] as String?);
        await db.into(db.invoices).insert(Invoice.fromJson(map));
      }

      for (final raw in (data['invoiceItems'] as List)) {
        await db.into(db.invoiceItems).insert(
            InvoiceItem.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['payments'] as List)) {
        await db.into(db.payments).insert(
            Payment.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['receipts'] as List)) {
        await db.into(db.receipts).insert(
            Receipt.fromJson(Map<String, dynamic>.from(raw as Map)));
      }

      for (final raw in (data['settings'] as List)) {
        await db.into(db.appSettings).insertOnConflictUpdate(
            AppSetting.fromJson(Map<String, dynamic>.from(raw as Map)));
      }
    });
  }
}

// lib/core/utils/image_utils.dart
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class ImageUtils {
  static const _uuid = Uuid();
  static const int maxSizeKB = 200;

  /// Pick image from gallery and compress, returns saved path
  static Future<String?> pickAndSaveLogo() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 75,
    );
    if (xfile == null) return null;
    return _saveImage(await xfile.readAsBytes(), 'logo');
  }

  /// Save a signature bitmap (already a byte array from signature pad)
  static Future<String?> saveSignature(Uint8List bytes) async {
    return _saveImage(bytes, 'sig');
  }

  static Future<String?> _saveImage(Uint8List bytes, String prefix) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final imgDir = Directory(p.join(dir.path, 'images'));
      if (!imgDir.existsSync()) imgDir.createSync(recursive: true);
      final filename = '${prefix}_${_uuid.v4()}.png';
      final file = File(p.join(imgDir.path, filename));
      await file.writeAsBytes(bytes);
      return file.path;
    } catch (e) {
      debugPrint('ImageUtils._saveImage error: $e');
      return null;
    }
  }

  static Future<void> deleteImage(String? path) async {
    if (path == null) return;
    final file = File(path);
    if (file.existsSync()) await file.delete();
  }
}

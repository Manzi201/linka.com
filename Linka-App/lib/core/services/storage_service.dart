import 'dart:io';
import 'package:path_provider/path_provider.dart';

class StorageService {
  static Future<Map<String, double>> getStorageUsage() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final tempDir = await getTemporaryDirectory();

      double docSize = await _getDirSize(docDir);
      double tempSize = await _getDirSize(tempDir);

      return {
        'documents': docSize,
        'cache': tempSize,
        'total': docSize + tempSize,
      };
    } catch (e) {
      return {'documents': 0, 'cache': 0, 'total': 0};
    }
  }

  static Future<double> _getDirSize(Directory dir) async {
    double totalSize = 0;
    try {
      if (await dir.exists()) {
        await for (var entity
            in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            totalSize += await entity.length();
          }
        }
      }
    } catch (e) {
      // Ignore errors for individual files
    }
    return totalSize;
  }

  static Future<void> clearCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (var entity in tempDir.list(recursive: false)) {
          if (entity is File) {
            await entity.delete();
          } else if (entity is Directory) {
            await entity.delete(recursive: true);
          }
        }
      }
    } catch (e) {
      // Ignore errors
    }
  }

  static String formatBytes(double bytes) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB", "TB"];
    var i = 0;
    while (bytes >= 1024 && i < suffixes.length - 1) {
      bytes /= 1024;
      i++;
    }
    return "${bytes.toStringAsFixed(1)} ${suffixes[i]}";
  }
}

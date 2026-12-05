import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Headers;

class UniversalStorageService {
  static final _dio = Dio();

  /// Uploads any file to Cloudflare R2 (with Supabase Storage fallback)
  /// bucket: 'posts', 'chat-files', etc.
  /// contentType: mime type
  static Future<String> uploadFile({
    required File file,
    required String fileName,
    required String bucket,
    String? contentType,
  }) async {
    final supabase = Supabase.instance.client;
    final mime = contentType ?? _guessMimeType(fileName);

    try {
      // 1. Try secure Cloudflare R2 upload via Edge Function
      try {
        final response = await supabase.functions.invoke(
          'get-r2-upload-url',
          body: {
            'fileName': fileName,
            'contentType': mime,
            'bucket': bucket,
          },
        );

        if (response.status == 200 && response.data != null) {
          final uploadUrl = response.data['uploadUrl'] as String;
          final publicUrl = response.data['publicUrl'] as String;

          // Direct PUT to Cloudflare R2
          await _dio.put(
            uploadUrl,
            data: file.openRead(),
            options: Options(
              headers: {
                'Content-Type': mime,
                Headers.contentLengthHeader: file.lengthSync(),
              },
            ),
          );
          return publicUrl;
        }
      } catch (funcError) {
        debugPrint(
            'R2 upload skipped or failed, falling back to Supabase: $funcError');
      }

      // 2. FALLBACK to Standard Supabase Storage
      final path = fileName.contains('/')
          ? fileName
          : fileName; // In case path is already complex
      await supabase.storage
          .from(bucket)
          .upload(path, file, fileOptions: FileOptions(contentType: mime));
      return supabase.storage.from(bucket).getPublicUrl(path);
    } catch (e) {
      throw Exception('Upload failed: $e');
    }
  }

  static String _guessMimeType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mp3':
        return 'audio/mpeg';
      case 'aac':
        return 'audio/aac';
      case 'wav':
        return 'audio/wav';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}

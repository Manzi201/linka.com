import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';

class PermissionService {
  static final PermissionService instance = PermissionService._();
  PermissionService._();

  /// Requests all essential permissions for the app
  Future<void> requestAllPermissions() async {
    try {
      // 1. Notifications
      await requestNotificationPermission();

      // 2. Camera & Microphone (Essential for Chat/Calls/Stories/Permissions)
      await [
        Permission.camera,
        Permission.microphone,
        Permission.contacts,
        Permission.location,
        Permission.phone,
        Permission.storage,
        Permission.mediaLibrary,
      ].request();

      // 3. Storage/Photos
      if (defaultTargetPlatform == TargetPlatform.android) {
        // For Android 13+ we need these specific ones, but permission_handler handles it
        await [
          Permission.photos,
          Permission.videos,
        ].request();
      } else {
        await Permission.photos.request();
      }
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
    }
  }

  Future<bool> requestNotificationPermission() async {
    final status = await Permission.notification.status;
    if (status.isDenied || status.isLimited) {
      final result = await Permission.notification.request();
      return result.isGranted;
    }
    return status.isGranted;
  }

  Future<bool> hasCameraPermission() async {
    return await Permission.camera.isGranted;
  }

  Future<bool> hasMicrophonePermission() async {
    return await Permission.microphone.isGranted;
  }

  Future<bool> hasNotificationPermission() async {
    return await Permission.notification.isGranted;
  }
}

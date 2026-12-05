// Stub for web platform — OfflineMessageQueue uses dart:io (not web compatible)
import 'package:flutter/foundation.dart';

class PendingMessage {
  final String id;
  final String senderId;
  final String? receiverId;
  final String? conversationId;
  final String? groupId;
  final bool isGroupMessage;
  final String content;
  final String messageType;
  final DateTime timestamp;

  PendingMessage({
    required this.id,
    required this.senderId,
    this.receiverId,
    this.conversationId,
    this.groupId,
    this.isGroupMessage = false,
    required this.content,
    required this.messageType,
    required this.timestamp,
  });
}

class OfflineMessageQueue {
  static OfflineMessageQueue? _instance;
  static OfflineMessageQueue get instance =>
      _instance ??= OfflineMessageQueue._();
  OfflineMessageQueue._();

  final ValueNotifier<List<PendingMessage>> pending =
      ValueNotifier<List<PendingMessage>>([]);

  Future<void> init() async {}
  Future<void> enqueue(PendingMessage msg) async {}
  Future<void> remove(String id) async {}
  List<PendingMessage> getAll() => [];
}

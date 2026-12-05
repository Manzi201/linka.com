import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// A pending message that was queued while offline.
class PendingMessage {
  final String id;
  final String senderId;

  // For 1-on-1 chats
  final String? receiverId;
  final String? conversationId;

  // For group chats
  final String? groupId;
  final bool isGroupMessage;

  final String? text;
  final String? filePath; // local path – will upload when online
  final String? fileType;
  final String? replyTo;
  final String? replyText;
  final DateTime timestamp;

  const PendingMessage({
    required this.id,
    required this.senderId,
    this.receiverId,
    this.conversationId,
    this.groupId,
    this.isGroupMessage = false,
    this.text,
    this.filePath,
    this.fileType,
    this.replyTo,
    this.replyText,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderId': senderId,
        'receiverId': receiverId,
        'conversationId': conversationId,
        'groupId': groupId,
        'isGroupMessage': isGroupMessage,
        'text': text,
        'filePath': filePath,
        'fileType': fileType,
        'replyTo': replyTo,
        'replyText': replyText,
        'timestamp': timestamp.toIso8601String(),
      };

  factory PendingMessage.fromJson(Map<String, dynamic> json) => PendingMessage(
        id: json['id'] as String,
        senderId: json['senderId'] as String,
        receiverId: json['receiverId'] as String?,
        conversationId: json['conversationId'] as String?,
        groupId: json['groupId'] as String?,
        isGroupMessage: json['isGroupMessage'] as bool? ?? false,
        text: json['text'] as String?,
        filePath: json['filePath'] as String?,
        fileType: json['fileType'] as String?,
        replyTo: json['replyTo'] as String?,
        replyText: json['replyText'] as String?,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

/// Manages saving and loading the offline message queue from SharedPreferences.
/// Exposes a [ValueNotifier] so widgets can react to queue changes.
class OfflineMessageQueue {
  static const _kPrefKey = 'linka_offline_msg_queue';
  static final OfflineMessageQueue instance = OfflineMessageQueue._();
  OfflineMessageQueue._();

  // Notified whenever the queue changes
  final ValueNotifier<List<PendingMessage>> pending =
      ValueNotifier<List<PendingMessage>>([]);

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await _reload();
  }

  Future<void> _reload() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getStringList(_kPrefKey) ?? [];
    pending.value = raw
        .map((s) {
          try {
            return PendingMessage.fromJson(
                jsonDecode(s) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<PendingMessage>()
        .toList();
  }

  Future<void> _save() async {
    _prefs ??= await SharedPreferences.getInstance();
    final encoded = pending.value.map((m) => jsonEncode(m.toJson())).toList();
    await _prefs!.setStringList(_kPrefKey, encoded);
  }

  /// Queue a 1-on-1 message for later delivery.
  Future<PendingMessage> queueDirect({
    required String senderId,
    required String receiverId,
    required String conversationId,
    String? text,
    File? file,
    String? fileType,
    String? replyTo,
    String? replyText,
  }) async {
    final msg = PendingMessage(
      id: const Uuid().v4(),
      senderId: senderId,
      receiverId: receiverId,
      conversationId: conversationId,
      isGroupMessage: false,
      text: text,
      filePath: file?.path,
      fileType: fileType,
      replyTo: replyTo,
      replyText: replyText,
      timestamp: DateTime.now().toUtc(),
    );
    pending.value = [...pending.value, msg];
    await _save();
    return msg;
  }

  /// Queue a group message for later delivery.
  Future<PendingMessage> queueGroup({
    required String senderId,
    required String groupId,
    String? text,
    File? file,
    String? fileType,
    String? replyTo,
    String? replyText,
  }) async {
    final msg = PendingMessage(
      id: const Uuid().v4(),
      senderId: senderId,
      groupId: groupId,
      conversationId: 'group_$groupId',
      isGroupMessage: true,
      text: text,
      filePath: file?.path,
      fileType: fileType,
      replyTo: replyTo,
      replyText: replyText,
      timestamp: DateTime.now().toUtc(),
    );
    pending.value = [...pending.value, msg];
    await _save();
    return msg;
  }

  /// Remove a successfully sent (or failed-forever) message from the queue.
  Future<void> remove(String id) async {
    pending.value = pending.value.where((m) => m.id != id).toList();
    await _save();
  }

  /// Remove all messages from queue (e.g. after bulk retry).
  Future<void> removeAll(List<String> ids) async {
    final idSet = ids.toSet();
    pending.value = pending.value.where((m) => !idSet.contains(m.id)).toList();
    await _save();
  }

  /// Messages pending for a specific conversation (direct or group).
  List<PendingMessage> pendingFor(String conversationId) =>
      pending.value.where((m) => m.conversationId == conversationId).toList();
}


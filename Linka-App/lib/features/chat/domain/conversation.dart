class Conversation {
  final String id;
  final List<String> participantIds;
  final String? lastMessage;
  final String? lastMessageSenderId;
  final DateTime lastMessageTimestamp;
  final bool isGroup;
  final String? groupId;
  final int unreadCount;
  final bool isPinned;
  final DateTime createdAt;

  Conversation({
    required this.id,
    required this.participantIds,
    this.lastMessage,
    this.lastMessageSenderId,
    required this.lastMessageTimestamp,
    this.isGroup = false,
    this.groupId,
    this.unreadCount = 0,
    this.isPinned = false,
    required this.createdAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> json, {String? userId}) {
    return Conversation(
      id: json['id'] as String,
      participantIds:
          (json['participant_ids'] as List).map((e) => e.toString()).toList(),
      lastMessage: json['last_message'] as String?,
      lastMessageSenderId: json['last_message_sender_id'] as String?,
      lastMessageTimestamp:
          DateTime.parse(json['last_message_timestamp'].toString()),
      isGroup: json['is_group'] as bool? ?? false,
      groupId: json['group_id'] as String?,
      unreadCount: json['unread_count'] as int? ?? 0,
      isPinned: userId != null &&
          (json['pinned_by'] as List?)?.contains(userId) == true,
      createdAt: DateTime.parse(json['created_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participant_ids': participantIds,
      'last_message': lastMessage,
      'last_message_sender_id': lastMessageSenderId,
      'last_message_timestamp': lastMessageTimestamp.toIso8601String(),
      'is_group': isGroup,
      'group_id': groupId,
      'unread_count': unreadCount,
      'is_pinned': isPinned,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Conversation copyWith({
    String? id,
    List<String>? participantIds,
    String? lastMessage,
    String? lastMessageSenderId,
    DateTime? lastMessageTimestamp,
    bool? isGroup,
    String? groupId,
    int? unreadCount,
    bool? isPinned,
    DateTime? createdAt,
  }) {
    return Conversation(
      id: id ?? this.id,
      participantIds: participantIds ?? this.participantIds,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      lastMessageTimestamp: lastMessageTimestamp ?? this.lastMessageTimestamp,
      isGroup: isGroup ?? this.isGroup,
      groupId: groupId ?? this.groupId,
      unreadCount: unreadCount ?? this.unreadCount,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}


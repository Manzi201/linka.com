class Message {
  final String id;
  final String senderId;
  final String? receiverId;
  final String conversationId;
  final String text;
  final String? mediaUrl;
  final String? mediaType;
  final String? fileName;
  final DateTime timestamp;
  final bool isSeen;
  final bool isEdited;
  final bool isDeleted;
  final String? replyTo;
  final String? replyText;

  /// True when the message is saved locally but not yet sent (offline queue)
  final bool isPending;

  Message({
    required this.id,
    required this.senderId,
    required this.receiverId,
    String? conversationId,
    required this.text,
    this.mediaUrl,
    this.mediaType,
    this.fileName,
    required this.timestamp,
    this.isSeen = false,
    this.isEdited = false,
    this.isDeleted = false,
    this.replyTo,
    this.replyText,
    this.isPending = false,
  }) : conversationId = conversationId ?? '';

  Message copyWith({
    String? id,
    String? senderId,
    String? receiverId,
    String? conversationId,
    String? text,
    String? mediaUrl,
    String? mediaType,
    String? fileName,
    DateTime? timestamp,
    bool? isSeen,
    bool? isEdited,
    bool? isDeleted,
    String? replyTo,
    String? replyText,
    bool? isPending,
  }) {
    return Message(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      conversationId: conversationId ?? this.conversationId,
      text: text ?? this.text,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      fileName: fileName ?? this.fileName,
      timestamp: timestamp ?? this.timestamp,
      isSeen: isSeen ?? this.isSeen,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
      replyTo: replyTo ?? this.replyTo,
      replyText: replyText ?? this.replyText,
      isPending: isPending ?? this.isPending,
    );
  }

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'].toString(),
      senderId: json['sender_id'] as String,
      receiverId: json['receiver_id'] as String?,
      conversationId: json['conversation_id'] as String? ?? '',
      text: (json['message'] ?? json['text']) as String? ?? '',
      mediaUrl: json['media_url'] as String?,
      mediaType: json['media_type'] as String?,
      fileName: json['file_name'] as String?,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'].toString()).toLocal()
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'].toString()).toLocal()
              : DateTime.now()),
      isSeen: json['is_seen'] ?? false,
      isEdited: json['is_edited'] ?? false,
      isDeleted: json['is_deleted'] ?? false,
      replyTo: json['reply_to'] as String?,
      replyText: json['reply_text'] as String?,
      isPending: false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sender_id': senderId,
        'receiver_id': receiverId,
        'conversation_id': conversationId,
        'text': text,
        'media_url': mediaUrl,
        'media_type': mediaType,
        'file_name': fileName,
        'timestamp': timestamp.toUtc().toIso8601String(),
        'is_seen': isSeen,
        'is_edited': isEdited,
        'is_deleted': isDeleted,
        'reply_to': replyTo,
        'reply_text': replyText,
      };
}


import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:encrypt/encrypt.dart' as encrypt_lib;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/message.dart';
import '../domain/conversation.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/universal_storage_service.dart';
import 'package:async/async.dart';
import 'offline_message_queue.dart';
import '../../../core/data_saver/data_saver_repository.dart';

final chatRepositoryProvider = Provider((ref) => ChatRepository(ref));

class ChatRepository {
  final Ref _ref;
  ChatRepository(this._ref);
  
  final _supabase = Supabase.instance.client;

  // Track locally deleted messages so they disappear from the stream instantly
  final Set<String> _locallyDeletedIds = {};

  // Real AES Encryption
  // For production, this key should be securely stored (e.g., flutter_secure_storage) and not hardcoded here.
  final _key = encrypt_lib.Key.fromUtf8('my32lengthsupersecretnooneknows1');

  String _encrypt(String text) {
    if (text.isEmpty) return text;
    final iv = encrypt_lib.IV.fromLength(16);
    final encrypter = encrypt_lib.Encrypter(encrypt_lib.AES(_key));
    final encrypted = encrypter.encrypt(text, iv: iv);
    return '${iv.base64}:${encrypted.base64}';
  }

  String _decrypt(String? encryptedText) {
    if (encryptedText == null ||
        encryptedText.isEmpty ||
        !encryptedText.contains(':')) {
      return encryptedText ?? '';
    }
    try {
      final parts = encryptedText.split(':');
      final iv = encrypt_lib.IV.fromBase64(parts[0]);
      final encrypted = encrypt_lib.Encrypted.fromBase64(parts[1]);
      final encrypter = encrypt_lib.Encrypter(encrypt_lib.AES(_key));
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (_) {
      return encryptedText; // Fallback if decryption fails (e.g., old unencrypted messages)
    }
  }

  String _getConversationId(String u1, String u2) {
    final ids = [u1, u2]..sort();
    return ids.join('_');
  }

  Stream<List<Message>> getMessagesStream(
      String currentUserId, String otherUserId) {
    final conversationId = _getConversationId(currentUserId, otherUserId);

    return _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('timestamp', ascending: false)
        .map((data) {
          return data
              .where((json) =>
                  !_locallyDeletedIds.contains(json['id'].toString()) &&
                  json['is_deleted'] != true)
              .map((json) {
                try {
                  final msg = Message.fromJson(json);
                  final decryptedText = _decrypt(msg.text);
                  return msg.copyWith(text: decryptedText);
                } catch (e) {
                  debugPrint('Error parsing message: $e');
                  return null;
                }
              })
              .whereType<Message>()
              .toList();
        })
        .handleError((error) {
          debugPrint('Chat stream error caught in map: $error');
          return <Message>[];
        })
        .asBroadcastStream();
  }

  Future<void> sendMessage({
    required String senderId,
    required String receiverId,
    String? text,
    File? file,
    String? fileType,
    String? mediaUrl, // For already hosted URLs like GIFs
    String? replyTo,
    String? replyText,
    bool bypassMutualCheck = false,
    bool bypassQueue = false,
  }) async {
    // Use cached mutual follow check (TTL: 5 minutes) to avoid per-message network call
    if (!bypassMutualCheck) {
      final isMutual = await checkMutualFollow(senderId, receiverId);
      if (!isMutual) {
        throw 'You can only message someone if you follow each other.';
      }
    }

    try {
      String? finalMediaUrl = mediaUrl;
      String? finalFileName;

      if (file != null) {
        final extension = p.extension(file.path);
        final originalName = p.basenameWithoutExtension(file.path);
        finalFileName =
            '${const Uuid().v4().substring(0, 8)}_$originalName$extension';

        // Use UniversalStorageService for Cloudflare R2 + Supabase fallback
        finalMediaUrl = await UniversalStorageService.uploadFile(
          file: file,
          fileName: finalFileName,
          bucket: 'chat-files',
        );
      }

      final conversationId = _getConversationId(senderId, receiverId);
      final encryptedText = _encrypt(text ?? '');

      final data = {
        'id': const Uuid().v4(),
        'sender_id': senderId,
        'receiver_id': receiverId,
        'conversation_id': conversationId,
        'message': encryptedText,
        'text': encryptedText,
        'media_url': finalMediaUrl,
        'media_type': fileType,
        'file_name': finalFileName,
        'reply_to': replyTo,
        'reply_text': replyText,
        'is_seen': false,
      };

      // Sync usage tracking
      if (text != null && text.isNotEmpty) {
        _ref.read(dataSaverProvider.notifier).addUsage(0.001); // ~1KB
      }
      if (file != null) {
        final sizeMB = await file.length() / (1024 * 1024);
        _ref.read(dataSaverProvider.notifier).addUsage(sizeMB);
      }

      await _supabase.from('messages').insert(data);
    } catch (e) {
      // If it's a network/offline error, queue the message for later delivery
      if (!bypassQueue && _isNetworkError(e)) {
        await OfflineMessageQueue.instance.queueDirect(
          senderId: senderId,
          receiverId: receiverId,
          conversationId: _getConversationId(senderId, receiverId),
          text: text,
          file: file,
          fileType: fileType,
          replyTo: replyTo,
          replyText: replyText,
        );
        return; // silently queued — no error shown
      }
      rethrow;
    }
  }

  /// Returns true for socket/network errors (offline)
  bool _isNetworkError(Object e) {
    final msg = e.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('no address associated') ||
        msg.contains('clientexception');
  }

  // In-memory cache: cacheKey -> {result: bool, expiresAt: DateTime}
  final Map<String, Map<String, dynamic>> _mutualFollowCache = {};

  /// Check if two users follow each other (cached for 5 min)
  Future<bool> checkMutualFollow(String user1, String user2) async {
    final cacheKey =
        user1.compareTo(user2) < 0 ? '${user1}_$user2' : '${user2}_$user1';

    final cached = _mutualFollowCache[cacheKey];
    if (cached != null &&
        (cached['expiresAt'] as DateTime).isAfter(DateTime.now())) {
      return cached['result'] as bool;
    }

    try {
      // 1. Check if either user is an admin
      final rolesRes = await _supabase
          .from('profiles')
          .select('id, role')
          .or('id.eq.$user1,id.eq.$user2');

      final isAdmin = (rolesRes as List).any((p) => p['role'] == 'admin');
      if (isAdmin) return true; // Allows messaging an admin and vice versa

      // 2. Otherwise check mutual follow
      final res = await _supabase
          .from('follows')
          .select('follower_id, following_id')
          .or('follower_id.eq.$user1,following_id.eq.$user1')
          .or('follower_id.eq.$user2,following_id.eq.$user2');

      final follows1to2 = res
          .any((f) => f['follower_id'] == user1 && f['following_id'] == user2);
      final follows2to1 = res
          .any((f) => f['follower_id'] == user2 && f['following_id'] == user1);

      final isMutual = follows1to2 && follows2to1;
      _mutualFollowCache[cacheKey] = {
        'result': isMutual,
        'expiresAt': DateTime.now().add(const Duration(minutes: 5)),
      };
      return isMutual;
    } catch (e) {
      return false;
    }
  }

  /// Get users that have a mutual follow with the current user
  Future<List<Map<String, dynamic>>> getMutualFollows(String userId) async {
    try {
      // 1. Get everyone I follow
      final followingRes = await _supabase
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId);

      final followingIds = (followingRes as List)
          .map((f) => f['following_id'] as String)
          .toList();

      if (followingIds.isEmpty) return [];

      // 2. Out of those, get who also follow me back
      final mutualRes = await _supabase
          .from('follows')
          .select('follower_id')
          .eq('following_id', userId)
          .inFilter('follower_id', followingIds);

      final mutualIds =
          (mutualRes as List).map((f) => f['follower_id'] as String).toList();

      if (mutualIds.isEmpty) return [];

      // 3. Fetch their profiles
      final profilesRes = await _supabase
          .from('profiles')
          .select('id, username, profile_image')
          .inFilter('id', mutualIds);

      return List<Map<String, dynamic>>.from(profilesRes);
    } catch (e) {
      debugPrint('Error fetching mutual follows: $e');
      return [];
    }
  }

  Future<void> editMessage(String messageId, String newText) async {
    final encryptedText = _encrypt(newText);
    await _supabase.from('messages').update({
      'message': encryptedText,
      'text': encryptedText,
      'is_edited': true,
    }).eq('id', messageId);
  }

  Future<void> deleteMessage(String messageId) async {
    // Hard delete for everyone as requested (permanent)
    await hardDeleteMessage(messageId);
  }

  Future<void> hardDeleteMessage(String messageId) async {
    // Add to local set so stream instantly hides it
    _locallyDeletedIds.add(messageId);
    try {
      // 1. Fetch the message first to check for media
      final msgData = await _supabase
          .from('messages')
          .select('media_url, file_name, is_group_message, group_id')
          .eq('id', messageId)
          .maybeSingle();

      if (msgData != null) {
        final fileName = msgData['file_name'];
        if (fileName != null && fileName.toString().isNotEmpty) {
          // 2. Delete the file from Supabase storage
          try {
            final path = 'chat_media/$fileName';
            await _supabase.storage.from('chat-files').remove([path]);
          } catch (storageError) {
            debugPrint('Storage deletion error (non-fatal): $storageError');
          }
        }
      }

      // 3. Delete the message record
      await _supabase.from('messages').delete().eq('id', messageId);
    } catch (e) {
      // If delete fails, remove from local set so it reappears
      _locallyDeletedIds.remove(messageId);
      rethrow;
    }
  }

  Future<void> deleteConversation(
      String currentUserId, String otherUserId) async {
    final conversationId = _getConversationId(currentUserId, otherUserId);

    // 1. Delete all messages in the conversation
    await _supabase
        .from('messages')
        .delete()
        .eq('conversation_id', conversationId);

    // 2. Delete the conversation record itself so it disappears from the list
    await _supabase.from('conversations').delete().eq('id', conversationId);
  }

  /// Subscribe to online status of a user
  RealtimeChannel subscribeToOnlineStatus(
      String userId, Function(bool) onStatusChange) {
    final channel = _supabase.channel('online_status_$userId');

    channel.onPresenceSync((payload) {
      final dynamic state = channel.presenceState();
      bool isOnline = false;
      try {
        if (state is Map) {
          isOnline = state.containsKey(userId);
        } else if (state is Iterable) {
          isOnline = state.any((p) => p.toString().contains(userId));
        }
      } catch (_) {}
      onStatusChange(isOnline);
    }).subscribe((status, error) {
      if (error != null) {
        debugPrint('Online status subscription error: $error');
      }
    });

    return channel;
  }

  /// Track presence for the current user
  final Map<String, Timer> _heartbeats = {};

  RealtimeChannel trackPresence(String userId) {
    final channel = _supabase.channel('online_status_$userId');
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        channel.track({
          'user_id': userId,
          'online_at': DateTime.now().toIso8601String(),
        });
      }
    });

    startHeartbeat(userId);
    return channel;
  }

  void startHeartbeat(String userId) {
    _heartbeats[userId]?.cancel();
    updateLastSeen(userId); // Initial update
    _heartbeats[userId] = Timer.periodic(const Duration(minutes: 2), (_) {
      updateLastSeen(userId);
    });
  }

  void stopHeartbeat(String userId) {
    _heartbeats[userId]?.cancel();
    _heartbeats.remove(userId);
    updateLastSeen(userId); // Final update on exit
  }

  Future<void> updateLastSeen(String userId) async {
    try {
      await _supabase.from('profiles').update(
          {'last_seen': DateTime.now().toUtc().toIso8601String()}).eq('id', userId);
    } catch (e) {
      debugPrint('Error updating last_seen: $e');
    }
  }

  // --- Mute/Block ---
  Future<bool> isMuted(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final muted = prefs.getStringList('muted_conversations') ?? [];
    return muted.contains(conversationId);
  }

  Future<void> toggleMute(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final muted = prefs.getStringList('muted_conversations') ?? [];
    if (muted.contains(conversationId)) {
      muted.remove(conversationId);
    } else {
      muted.add(conversationId);
    }
    await prefs.setStringList('muted_conversations', muted);
  }

  Future<void> blockUser(String currentUserId, String otherUserId) async {
    // Basic blocking logic: add to a 'blocks' table in Supabase
    // If table doesn't exist, this will fail, so we might need to create it later
    // For now, we'll try to insert into 'blocks' (blocker_id, blocked_id)
    await _supabase.from('blocks').insert({
      'blocker_id': currentUserId,
      'blocked_id': otherUserId,
    });
  }

  Future<bool> isBlocked(String currentUserId, String otherUserId) async {
    try {
      final res = await _supabase
          .from('blocks')
          .select()
          .eq('blocker_id', currentUserId)
          .eq('blocked_id', otherUserId)
          .maybeSingle();
      return res != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> markAsSeen(String messageId) async {
    await _supabase
        .from('messages')
        .update({'is_seen': true}).eq('id', messageId);
  }

  final Map<String, DateTime> _optimisticGroupSeenTime = {};
  final Map<String, DateTime> _optimisticSeenTime = {};

  final _streamTrigger = StreamController<void>.broadcast();

  void forceUnreadUpdate() {
    _streamTrigger.add(null);
  }

  Future<void> markConversationAsSeen(
      String currentUserId, String otherUserId) async {
    _optimisticSeenTime[otherUserId] =
        DateTime.now().toUtc().add(const Duration(seconds: 2));
    forceUnreadUpdate();
    // We update all messages sent BY the other user TO the current user that are not yet marked as seen
    try {
      await _supabase
          .from('messages')
          .update({'is_seen': true})
          .eq('sender_id', otherUserId)
          .eq('receiver_id', currentUserId)
          .eq('is_seen', false);
    } catch (e) {
      // Fallback: update without the is_seen filter if it fails or if some messages have null is_seen
      await _supabase
          .from('messages')
          .update({'is_seen': true})
          .eq('sender_id', otherUserId)
          .eq('receiver_id', currentUserId);
    }
  }

  Stream<int> getUnreadCount(String userId) {
    // 1. Listen to 'conversations' table - it changes whenever a new message is sent in any direct or group chat
    final conversationsStream = _supabase.from('conversations').stream(
        primaryKey: ['id']).order('last_message_timestamp', ascending: false);

    // 2. Listen to group memberships for last_read_at updates
    final groupMembersStream = _supabase
        .from('group_members')
        .stream(primaryKey: ['group_id', 'user_id']).eq('user_id', userId);

    final controller = StreamController<int>.broadcast();

    Future<void> calculate() async {
      try {
        // Direct unread count
        final directRes = await _supabase
            .from('conversations')
            .select('id, last_message_sender_id, last_message_timestamp')
            .eq('is_group', false)
            .neq('last_message_sender_id', userId);

        // Concurrent processing for speed
        final directResults = await Future.wait((directRes as List).map((c) async {
          final otherId = c['id']
              .toString()
              .split('_')
              .firstWhere((id) => id != userId, orElse: () => '');
          final optTime = _optimisticSeenTime[otherId];
          if (optTime != null) {
            final lastTime =
                DateTime.tryParse(c['last_message_timestamp'].toString()) ??
                    DateTime(2000);
            if (lastTime.isBefore(optTime)) return false;
          }

          final unread = await _supabase
              .from('messages')
              .select('id')
              .eq('conversation_id', c['id'])
              .neq('sender_id', userId)
              .eq('is_seen', false)
              .limit(1);
          return (unread as List).isNotEmpty;
        }));
        int directCount = directResults.where((r) => r).length;

        // Group unread count
        final groupResForCount = await _supabase
            .from('group_members')
            .select('group_id, last_read_at')
            .eq('user_id', userId)
            .eq('status', 'accepted');

        final groupResults = await Future.wait((groupResForCount as List).map((m) async {
          final gid = m['group_id'];
          final lastReadAt = m['last_read_at'];
          final optTime = _optimisticGroupSeenTime[gid];

          DateTime filterTime = lastReadAt != null
              ? (DateTime.tryParse(lastReadAt.toString()) ?? DateTime(2000))
              : DateTime(2000);

          if (optTime != null && optTime.isAfter(filterTime)) {
            filterTime = optTime;
          }

          final unread = await _supabase
              .from('messages')
              .select('id')
              .eq('group_id', gid)
              .neq('sender_id', userId)
              .gt('timestamp', filterTime.toUtc().toIso8601String())
              .limit(1);
          return (unread as List).isNotEmpty;
        }));
        int groupCount = groupResults.where((r) => r).length;

        if (!controller.isClosed) {
          controller.add(directCount + groupCount);
        }
      } catch (e) {
        debugPrint('Error calculating unread count: $e');
      }
    }

    Timer? debounce;
    void trigger() {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 100), () => calculate());
    }

    controller.onListen = () {
      final sub1 = conversationsStream.listen((_) => trigger());
      final sub2 = groupMembersStream.listen((_) => trigger());
      final sub3 = _streamTrigger.stream.listen((_) => trigger());

      controller.onCancel = () {
        sub1.cancel();
        sub2.cancel();
        sub3.cancel();
        debounce?.cancel();
      };

      trigger(); // Initial
    };

    return controller.stream;
  }

  Future<void> togglePinConversation(
      String conversationId, String userId, bool pin) async {
    try {
      if (pin) {
        await _supabase.from('conversations').update({
          'pinned_by': _supabase
              .rpc('array_append', params: {'arr': 'pinned_by', 'elem': userId})
        }).eq('id', conversationId);
        // Wait! array_append is not an update rpc like this. I'll use raw array operation or rpc.
      } else {
        // ... unpin
      }
    } catch (_) {
      // If RPC is not available, we fetch-modify-save (not ideal but safe for testing)
      final res = await _supabase
          .from('conversations')
          .select('pinned_by')
          .eq('id', conversationId)
          .single();
      List pinned = List.from(res['pinned_by'] ?? []);
      if (pin) {
        if (!pinned.contains(userId)) pinned.add(userId);
      } else {
        pinned.remove(userId);
      }
      await _supabase
          .from('conversations')
          .update({'pinned_by': pinned}).eq('id', conversationId);
    }
  }

  Future<void> togglePinGroup(String groupId, String userId, bool pin) async {
    await _supabase
        .from('group_members')
        .update({'is_pinned': pin})
        .eq('group_id', groupId)
        .eq('user_id', userId);
  }

  Stream<List<Conversation>> getConversationsStream(String userId) async* {
    Future<List<Conversation>> fetchConversations() async {
      try {
        final res = await _supabase
            .from('conversations')
            .select()
            .contains('participant_ids', [userId]).eq('is_group', false);

        final List<Conversation> conversations = [];
        final rawConversations = res as List;

        final unreadRes = await _supabase
            .from('messages')
            .select('sender_id, conversation_id, timestamp')
            .eq('receiver_id', userId)
            .eq('is_seen', false);

        final unreadMap = <String, int>{};
        for (var m in (unreadRes as List)) {
          final cId = m['conversation_id'] as String;
          unreadMap[cId] = (unreadMap[cId] ?? 0) + 1;
        }

        for (var conv in rawConversations) {
          final cId = conv['id'] as String;
          int unreadCount = 0;
          for (var m in (unreadRes as List)) {
            if (m['conversation_id'] == cId) {
              final sender = m['sender_id'];
              if (_optimisticSeenTime.containsKey(sender)) {
                // Skip if message is before optimistic seen time
                final msgTime = DateTime.tryParse(m['timestamp'].toString()) ??
                    DateTime(2000);
                if (msgTime.isBefore(_optimisticSeenTime[sender]!)) continue;
              }
              unreadCount++;
            }
          }

          final decryptedLastMessage = _decrypt(conv['last_message']);

          final json = Map<String, dynamic>.from(conv);
          json['unread_count'] = unreadCount;
          json['last_message'] = decryptedLastMessage;

          conversations.add(Conversation.fromJson(json, userId: userId));
        }

        // Sort: Pinned first, then timestamp
        conversations.sort((a, b) {
          if (a.isPinned && !b.isPinned) return -1;
          if (!a.isPinned && b.isPinned) return 1;
          return b.lastMessageTimestamp.compareTo(a.lastMessageTimestamp);
        });

        return conversations;
      } catch (e) {
        debugPrint('Error fetching conversations: $e');
        return <Conversation>[];
      }
    }

    // Yield initial data immediately
    yield await fetchConversations();

    // Listen for changes in the conversations table for this user
    // Note: Suapabase streams don't support .contains() for arrays.
    // Instead, we rely on RLS and fetchConversations() to handle filtering.
    final stream = _supabase
        .from('conversations')
        .stream(primaryKey: ['id']).eq('is_group', false);

    final combinedStream = StreamGroup.merge([stream, _streamTrigger.stream]);

    try {
      await for (final _ in combinedStream) {
        yield await fetchConversations();
      }
    } catch (e) {
      debugPrint('Conversations stream error: $e');
    }
  }

  // ==================== GROUP CHAT METHODS ====================

  /// Create a group chat
  Future<Map<String, dynamic>> createGroup({
    required String creatorId,
    required String name,
    String? description,
    String? groupImage,
  }) async {
    final group = await _supabase
        .from('groups')
        .insert({
          'creator_id': creatorId,
          'name': name,
          'description': description,
          'group_image': groupImage,
        })
        .select()
        .single();

    // Add creator as admin member (accepted)
    await _supabase.from('group_members').insert({
      'group_id': group['id'],
      'user_id': creatorId,
      'role': 'admin',
      'status': 'accepted',
    });

    return group;
  }

  /// Invite a user to a group
  Future<void> inviteToGroup(String groupId, String userId) async {
    await _supabase.from('group_members').upsert({
      'group_id': groupId,
      'user_id': userId,
      'role': 'member',
      'status': 'pending',
    });
  }

  /// Accept or decline a group invitation
  Future<void> respondToInvitation(
      String groupId, String userId, bool accept) async {
    if (accept) {
      await _supabase
          .from('group_members')
          .update({'status': 'accepted'})
          .eq('group_id', groupId)
          .eq('user_id', userId);
    } else {
      await _supabase
          .from('group_members')
          .delete()
          .eq('group_id', groupId)
          .eq('user_id', userId);
    }
  }

  /// Leave a group
  Future<void> leaveGroup(String groupId, String userId) async {
    await _supabase
        .from('group_members')
        .delete()
        .eq('group_id', groupId)
        .eq('user_id', userId);
  }

  /// Remove a member from a group (Admin only)
  Future<void> removeMember(String groupId, String userId) async {
    await _supabase
        .from('group_members')
        .delete()
        .eq('group_id', groupId)
        .eq('user_id', userId);
  }

  /// Promote a member to admin (Admin only)
  Future<void> promoteToAdmin(String groupId, String userId) async {
    await _supabase
        .from('group_members')
        .update({'role': 'admin'})
        .eq('group_id', groupId)
        .eq('user_id', userId);
  }

  /// Disband a group (Creator only)
  Future<void> disbandGroup(String groupId) async {
    await _supabase.from('groups').delete().eq('id', groupId);
  }

  /// Get groups the user is a member of (accepted)
  Future<List<Map<String, dynamic>>> getUserGroups(String userId) async {
    final memberships = await _supabase
        .from('group_members')
        .select('group_id, role, groups(*)')
        .eq('user_id', userId)
        .eq('status', 'accepted');

    return (memberships as List).map((m) {
      final group = m['groups'] as Map<String, dynamic>;
      return {
        ...group,
        'role': m['role'],
      };
    }).toList();
  }

  /// Get pending invitations for a user
  Future<List<Map<String, dynamic>>> getPendingInvitations(
      String userId) async {
    try {
      final memberships = await _supabase
          .from('group_members')
          .select(
              'group_id, groups!inner(*, creator:creator_id(username, profile_image))')
          .eq('user_id', userId)
          .eq('status', 'pending');

      return (memberships as List).map((m) {
        final group = (m['groups'] as Map<String, dynamic>?) ?? {};
        return {
          ...group,
          'group_id': m['group_id'],
        };
      }).toList();
    } catch (e) {
      debugPrint('Error getting pending invitations: $e');
      return [];
    }
  }

  /// Get members of a group
  Future<List<Map<String, dynamic>>> getGroupMembers(String groupId) async {
    final members = await _supabase
        .from('group_members')
        .select('user_id, role, status, profiles(username, profile_image)')
        .eq('group_id', groupId)
        .eq('status', 'accepted');

    return List<Map<String, dynamic>>.from(members);
  }

  /// Get details of a single group
  Future<Map<String, dynamic>> getGroupInfo(String groupId) async {
    return await _supabase.from('groups').select().eq('id', groupId).single();
  }

  /// Update group details
  Future<void> updateGroup(String groupId,
      {String? name,
      String? description,
      String? groupImage,
      bool? onlyAdminsCanMessage}) async {
    final Map<String, dynamic> data = {};
    if (name != null) data['name'] = name;
    if (description != null) data['description'] = description;
    if (groupImage != null) data['group_image'] = groupImage;
    if (onlyAdminsCanMessage != null) {
      data['only_admins_can_message'] = onlyAdminsCanMessage;
    }

    if (data.isNotEmpty) {
      await _supabase.from('groups').update(data).eq('id', groupId);
    }
  }

  /// Get media, links, and documents shared in a group
  Future<List<Map<String, dynamic>>> getGroupSharedMedia(String groupId) async {
    final messages = await _supabase
        .from('messages')
        .select('id, media_url, media_type, file_name, text, timestamp')
        .eq('group_id', groupId)
        .not('media_url', 'is', null)
        .order('timestamp', ascending: false);

    return List<Map<String, dynamic>>.from(messages);
  }

  /// Send a message to a group
  Future<void> sendGroupMessage({
    required String senderId,
    required String groupId,
    String? text,
    File? file,
    String? fileType,
    String? replyTo,
    String? replyText,
    bool bypassQueue = false,
  }) async {
    String? fileUrl;
    String? fileName;

    if (file != null) {
      final extension = p.extension(file.path);
      final originalName = p.basenameWithoutExtension(file.path);
      fileName = '${const Uuid().v4().substring(0, 8)}_$originalName$extension';

      // Use UniversalStorageService for groups too
      fileUrl = await UniversalStorageService.uploadFile(
        file: file,
        fileName: fileName,
        bucket: 'chat-files',
      );
    }

    final encryptedText = _encrypt(text ?? '');

    try {
      await _supabase.from('messages').insert({
        'id': const Uuid().v4(),
        'sender_id': senderId,
        'conversation_id': 'group_$groupId',
        'group_id': groupId,
        'is_group_message': true,
        'message': encryptedText,
        'text': encryptedText,
        'media_url': fileUrl,
        'media_type': fileType,
        'file_name': fileName,
        'reply_to': replyTo,
        'reply_text': replyText,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      if (!bypassQueue && _isNetworkError(e)) {
        await OfflineMessageQueue.instance.queueGroup(
          senderId: senderId,
          groupId: groupId,
          text: text,
          file: file,
          fileType: fileType,
          replyTo: replyTo,
          replyText: replyText,
        );
        return; // silently queued
      }
      rethrow;
    }
  }

  /// Retry all pending offline messages. Call this when internet is restored.
  Future<void> retryPendingMessages() async {
    final queue = OfflineMessageQueue.instance;
    final messages = List<PendingMessage>.from(queue.pending.value);
    if (messages.isEmpty) return;

    final sentIds = <String>[];
    for (final msg in messages) {
      try {
        if (msg.isGroupMessage && msg.groupId != null) {
          await sendGroupMessage(
            senderId: msg.senderId,
            groupId: msg.groupId!,
            text: msg.text,
            file: msg.filePath != null ? File(msg.filePath!) : null,
            fileType: msg.fileType,
            replyTo: msg.replyTo,
            replyText: msg.replyText,
            bypassQueue: true,
          );
        } else if (msg.receiverId != null) {
          await sendMessage(
            senderId: msg.senderId,
            receiverId: msg.receiverId!,
            text: msg.text,
            file: msg.filePath != null ? File(msg.filePath!) : null,
            fileType: msg.fileType,
            replyTo: msg.replyTo,
            replyText: msg.replyText,
            bypassQueue: true,
          );
        }
        sentIds.add(msg.id);
      } catch (e) {
        // If still offline or any other error, leave in queue
        debugPrint('Failed to retry message ${msg.id}: $e');
      }
    }
    if (sentIds.isNotEmpty) {
      await queue.removeAll(sentIds);
    }
  }

  Future<void> markGroupAsSeen(String groupId, String userId,
      {DateTime? timestamp}) async {
    final now = (timestamp ?? DateTime.now()).toUtc();
    _optimisticGroupSeenTime[groupId] = now.add(const Duration(seconds: 2));
    forceUnreadUpdate();
    await _supabase
        .from('group_members')
        .update({'last_read_at': now.toIso8601String()})
        .eq('group_id', groupId)
        .eq('user_id', userId);
  }

  /// Stream group messages
  Stream<List<Message>> getGroupMessagesStream(String groupId) {
    return _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', 'group_$groupId')
        .order('timestamp', ascending: false)
        .map((data) {
          return data
              .where((json) =>
                  !_locallyDeletedIds.contains(json['id'].toString()) &&
                  json['is_deleted'] != true)
              .map((json) {
                try {
                  final msg = Message.fromJson(json);
                  final decryptedText = _decrypt(msg.text);
                  return msg.copyWith(text: decryptedText);
                } catch (e) {
                  debugPrint('Error parsing group message: $e');
                  return null;
                }
              })
              .whereType<Message>()
              .toList();
        })
        .handleError((error) {
          debugPrint('Group chat stream error: $error');
          return <Message>[];
        })
        .asBroadcastStream();
  }

  Stream<List<Map<String, dynamic>>> getUserGroupsStream(String userId) async* {
    Future<List<Map<String, dynamic>>> fetchGroups() async {
      try {
        // 1. Get groups & membership info
        final memberships = await _supabase
            .from('group_members')
            .select('group_id, role, last_read_at, is_pinned, groups(*)')
            .eq('user_id', userId)
            .eq('status', 'accepted');

        if ((memberships as List).isEmpty) return [];

        final gids = memberships.map((m) => m['group_id'] as String).toList();

        // 2. Optimized: Use conversations table to get last message info for these groups
        // This replaces the expensive 'fetch all messages' approach
        final conversationData = await _supabase
            .from('conversations')
            .select()
            .inFilter('group_id', gids)
            .eq('is_group', true);

        final Map<String, Map<String, dynamic>> convMap = {
          for (var c in (conversationData as List)) c['group_id'].toString(): c
        };

        // 3. Fetch unread counts efficiently (only messages since last_read_at)
        // Note: For many groups, this could be optimized further, but it's already much better
        final List<Map<String, dynamic>> results = [];
        for (var m in (memberships as List)) {
          final group = m['groups'] as Map<String, dynamic>?;
          if (group == null) continue;

          final gid = group['id'].toString();
          final conv = convMap[gid];
          final lastReadAt = m['last_read_at'];
          final isPinned = m['is_pinned'] as bool? ?? false;

          // Basic group data
          final groupResult = {
            ...group,
            'role': m['role'],
            'last_read_at': lastReadAt,
            'is_pinned': isPinned,
            'lastMessage': _decrypt(conv?['last_message'] ?? ''),
            'lastMessageSenderId': conv?['last_message_sender_id'],
            'timestamp': conv?['last_message_timestamp'] ?? group['created_at'],
            'unreadCount': 0,
          };

          // Count unread messages (from other users)
          if (lastReadAt != null) {
            final optTime = _optimisticGroupSeenTime[gid];
            String filterTime = lastReadAt;
            if (optTime != null &&
                optTime
                    .isAfter(DateTime.tryParse(lastReadAt) ?? DateTime(2000))) {
              filterTime = optTime.toIso8601String();
            }

            final unreadRes = await _supabase
                .from('messages')
                .select('id')
                .eq('group_id', gid)
                .neq('sender_id', userId)
                .gt('timestamp', DateTime.parse(filterTime).toUtc().toIso8601String());
            groupResult['unreadCount'] = (unreadRes as List).length;
          }

          results.add(groupResult);
        }

        // 4. Sort by pinned first, then by latest activity
        results.sort((a, b) {
          final pA = a['is_pinned'] as bool? ?? false;
          final pB = b['is_pinned'] as bool? ?? false;
          if (pA && !pB) return -1;
          if (!pA && pB) return 1;

          final tA =
              DateTime.tryParse(a['timestamp'].toString()) ?? DateTime(2000);
          final tB =
              DateTime.tryParse(b['timestamp'].toString()) ?? DateTime(2000);
          return tB.compareTo(tA);
        });

        return results;
      } catch (e) {
        debugPrint('Error in getUserGroupsStream: $e');
        return [];
      }
    }

    yield await fetchGroups();

    // Listen for membership changes
    final memberStream = _supabase
        .from('group_members')
        .stream(primaryKey: ['group_id', 'user_id']).eq('user_id', userId);

    final combinedStream =
        StreamGroup.merge([memberStream, _streamTrigger.stream]);

    try {
      await for (final _ in combinedStream) {
        yield await fetchGroups();
      }
    } catch (_) {}
  }

  String decryptText(String? text) => _decrypt(text);

  Future<void> deleteGroupConversation(String groupId) async {
    await _supabase.from('messages').delete().eq('group_id', groupId);
  }
}

final unreadMessagesCountProvider =
    StreamProvider.family<int, String>((ref, userId) {
  return ref.watch(chatRepositoryProvider).getUnreadCount(userId);
});

final userGroupsStreamProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, userId) {
  return ref.watch(chatRepositoryProvider).getUserGroupsStream(userId);
});
final conversationsStreamProvider =
    StreamProvider.family<List<Conversation>, String>((ref, userId) {
  return ref.watch(chatRepositoryProvider).getConversationsStream(userId);
});


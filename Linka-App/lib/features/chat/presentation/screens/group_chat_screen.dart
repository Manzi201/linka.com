import 'dart:io';
import 'dart:ui';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;
import 'dart:async';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:linka_app/shared/widgets/full_screen_image_viewer.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../widgets/chat_background.dart';
import '../../../../shared/widgets/promoted_ads_ticker.dart';
import '../../../../shared/widgets/ad_promotion_widgets.dart';
import '../../data/chat_repository.dart';
import '../../domain/message.dart';
import '../widgets/chat_media_widgets.dart';
import 'group_info_screen.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import '../../../dashboard/data/dashboard_repository.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../../../../core/localization/app_translations.dart';
import '../../data/offline_message_queue.dart';

class GroupChatScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String groupName;
  final String? groupImage;

  const GroupChatScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    this.groupImage,
  });

  @override
  ConsumerState<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends ConsumerState<GroupChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final _supabase = Supabase.instance.client;
  late String _currentUserId;
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  bool _hasRecordedAudio = false;
  String? _recordingPath;
  bool _isSending = false;
  Message? _replyMessage;
  Message? _editingMessage;

  final Map<String, Map<String, dynamic>> _profileCache = {};
  String? _userRole;

  bool _onlyAdminsCanMessage = false;
  bool _isCreator = false;
  late Stream<List<Message>> _messagesStream;
  StreamSubscription? _messageSubscription;
  String? _lastMessageId;
  final AudioPlayer _uiActionPlayer = AudioPlayer();
  Timer? _adTimer;
  final List<Map<String, dynamic>> _sessionAds = [];
  final Set<String> _shownAdIds = {};
  DateTime? _lastAdCycleEndTime;
  bool _showEmoji = false;
  final FocusNode _focusNode = FocusNode();

  final Set<String> _locallyDeletedIds = {};

  // Typing indicators
  late RealtimeChannel _presenceChannel;
  final Set<String> _typingUsers = {};
  Timer? _typingTimer;
  bool _iAmTyping = false;

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  @override
  void initState() {
    super.initState();
    _currentUserId = _supabase.auth.currentUser?.id ?? '';
    _messagesStream =
        ref.read(chatRepositoryProvider).getGroupMessagesStream(widget.groupId);
    _loadGroupSettings();
    _markAsSeen();
    _startAdTimer();
    _setupPresence();

    // Listen for new messages to play sound
    _messageSubscription = _messagesStream.listen((messages) {
      if (messages.isNotEmpty) {
        final latestMsg =
            messages.first; // Stream is ordered by created_at DESC
        if (_lastMessageId != null &&
            latestMsg.id != _lastMessageId &&
            latestMsg.senderId != _currentUserId) {
          _playReceiveSound();
          _markAsSeen();
        }
        _lastMessageId = latestMsg.id;
      }
    });

    // Mark as seen initially when entering
    _markAsSeen();
  }

  void _playReceiveSound() {
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.lightImpact();
  }

  void _playSendSound() {
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();
  }

  Future<void> _loadGroupSettings() async {
    try {
      final myMembership = await _supabase
          .from('group_members')
          .select('role')
          .eq('group_id', widget.groupId)
          .eq('user_id', _currentUserId)
          .maybeSingle();

      final groupData = await _supabase
          .from('groups')
          .select('creator_id, only_admins_can_message')
          .eq('id', widget.groupId)
          .single();

      if (mounted) {
        setState(() {
          _userRole = myMembership?['role'];
          _isCreator = groupData['creator_id'] == _currentUserId;
          _onlyAdminsCanMessage = groupData['only_admins_can_message'] ?? false;
        });
      }
    } catch (_) {}
  }

  Future<void> _markAsSeen([DateTime? timestamp]) async {
    await ref
        .read(chatRepositoryProvider)
        .markGroupAsSeen(widget.groupId, _currentUserId, timestamp: timestamp);
  }

  @override
  void dispose() {
    _adTimer?.cancel();
    _typingTimer?.cancel();
    _presenceChannel.unsubscribe();
    _messageSubscription?.cancel();
    _messageController.dispose();
    _focusNode.dispose();
    _audioRecorder.dispose();
    _uiActionPlayer.dispose();
    super.dispose();
  }

  void _setupPresence() {
    _presenceChannel = _supabase.channel('group_presence_${widget.groupId}');

    _presenceChannel
        .onBroadcast(
            event: 'typing',
            callback: (payload) {
              final String userId = payload['user_id'];
              final bool isTyping = payload['is_typing'];
              final String username = payload['username'] ?? 'Someone';

              if (userId != _currentUserId) {
                setState(() {
                  if (isTyping) {
                    _typingUsers.add(username);
                  } else {
                    _typingUsers.remove(username);
                  }
                });
              }
            })
        .subscribe();
  }

  void _sendTypingStatus(bool isTyping) {
    if (_iAmTyping == isTyping) return;
    _iAmTyping = isTyping;

    _presenceChannel.sendBroadcastMessage(
      event: 'typing',
      payload: {
        'user_id': _currentUserId,
        'username':
            _supabase.auth.currentUser?.userMetadata?['username'] ?? 'User',
        'is_typing': isTyping,
      },
    );
  }

  void _onMessageChanged(String value) {
    if (value.isNotEmpty) {
      _sendTypingStatus(true);
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(seconds: 2), () {
        _sendTypingStatus(false);
      });
    } else {
      _sendTypingStatus(false);
    }
  }

  void _startAdTimer() {
    // Check every 2 minutes if we should show next ad
    _adTimer = Timer.periodic(const Duration(minutes: 2), (timer) {
      if (mounted) {
        _fetchNextAd();
      }
    });
  }

  Future<void> _fetchNextAd() async {
    try {
      final repo = ref.read(dashboardRepositoryProvider);
      final ads = await repo.getActiveAds();
      if (ads.isEmpty) return;

      if (mounted) {
        // Filter out ads already shown in this cycle
        final availableAds = ads
            .where((ad) => !_shownAdIds.contains(ad['id'].toString()))
            .toList();

        if (availableAds.isEmpty) {
          // All ads in this cycle have been shown
          _lastAdCycleEndTime ??= DateTime.now();

          // Check if 45 minutes have passed since last cycle ended
          if (DateTime.now().difference(_lastAdCycleEndTime!).inMinutes < 45) {
            return; // Still in 45-minute cooldown
          } else {
            // Cooldown over! Reset tracker to start new cycle
            _shownAdIds.clear();
            _lastAdCycleEndTime = null;
          }
        }

        // Show one ad from the remaining pool
        final pool = availableAds.isEmpty ? ads : availableAds;
        final selectedAd = pool[DateTime.now().second % pool.length];
        final ad = Map<String, dynamic>.from(selectedAd);

        _shownAdIds.add(ad['id'].toString());
        ad['is_ad'] = true;
        ad['timestamp'] = DateTime.now();
        ad['session_id'] = DateTime.now().millisecondsSinceEpoch.toString();

        setState(() {
          _sessionAds.insert(0, ad);
        });

        // Ad disappears after 60 seconds
        Timer(const Duration(seconds: 60), () {
          if (mounted) {
            setState(() {
              _sessionAds
                  .removeWhere((a) => a['session_id'] == ad['session_id']);
            });
          }
        });
      }
    } catch (e) {
      debugPrint('Error fetching ad: $e');
    }
  }

  Future<Map<String, dynamic>?> _getSenderProfile(String userId) async {
    if (_profileCache.containsKey(userId)) return _profileCache[userId];
    try {
      final profile = await _supabase
          .from('profiles')
          .select('username, profile_image')
          .eq('id', userId)
          .maybeSingle();
      if (profile != null) _profileCache[userId] = profile;
      return profile;
    } catch (_) {
      return null;
    }
  }

  Future<void> _sendTextMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    if (_isSending) return;
    final text = _messageController.text.trim();
    _messageController.clear();
    _isSending = true;
    _playSendSound();
    try {
      if (_editingMessage != null) {
        await ref
            .read(chatRepositoryProvider)
            .editMessage(_editingMessage!.id, text);
        if (mounted) setState(() => _editingMessage = null);
      } else {
        await ref.read(chatRepositoryProvider).sendGroupMessage(
              senderId: _currentUserId,
              groupId: widget.groupId,
              text: text,
              replyTo: _replyMessage?.id,
              replyText: _replyMessage?.text,
            );
        if (mounted) setState(() => _replyMessage = null);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e')),
        );
        _messageController.text = text;
      }
    } finally {
      _isSending = false;
    }
  }

  Future<void> _sendMediaMessage(File file, String type,
      {String? metadata}) async {
    if (_isSending) return;
    _isSending = true;
    _playSendSound();
    try {
      await ref.read(chatRepositoryProvider).sendGroupMessage(
            senderId: _currentUserId,
            groupId: widget.groupId,
            file: file,
            fileType: type,
            text: metadata,
            replyTo: _replyMessage?.id,
            replyText: _replyMessage?.text,
          );
      if (mounted) setState(() => _replyMessage = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send file: $e')),
        );
      }
    } finally {
      _isSending = false;
    }
  }

  Future<void> _startRecording() async {
    try {
      if (await Permission.microphone.request().isGranted) {
        final directory = await getApplicationDocumentsDirectory();
        _recordingPath = p.join(directory.path,
            'group_recording_${DateTime.now().millisecondsSinceEpoch}.m4a');
        const config = RecordConfig();
        await _audioRecorder.start(config, path: _recordingPath!);
        if (mounted) setState(() => _isRecording = true);
      }
    } catch (e) {
      debugPrint('Start recording error: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
        _recordingPath = path;
        _hasRecordedAudio = path != null;
      });
    } catch (e) {
      debugPrint('Stop recording error: $e');
    }
  }

  void _sendRecordedAudio() {
    if (_recordingPath != null && !_isSending) {
      _sendMediaMessage(File(_recordingPath!), 'audio');
      setState(() {
        _hasRecordedAudio = false;
        _recordingPath = null;
      });
    }
  }

  void _deleteRecordedAudio() {
    setState(() {
      _hasRecordedAudio = false;
      _recordingPath = null;
    });
  }

  Future<void> _pickAnyFile() async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      
      isScrollControlled: true,
      builder: (context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, MediaQuery.of(context).padding.bottom + 20),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.85),
              border: Border(
                top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.2), width: 1.5),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20, top: 4),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFileOption(
                          Icons.image_rounded,
                          'Gallery',
                          const Color(0xFFBF59CF),
                          () => _pickFile('image'),
                          theme),
                      const SizedBox(width: 20),
                      _buildFileOption(
                          Icons.camera_alt_rounded,
                          'Camera',
                          const Color(0xFFFF2E74),
                          () => _pickFile('camera'),
                          theme),
                      const SizedBox(width: 20),
                      _buildFileOption(
                          Icons.insert_drive_file_rounded,
                          'Document',
                          const Color(0xFF7F66FF),
                          () => _pickFile('any'),
                          theme),
                      const SizedBox(width: 20),
                      _buildFileOption(
                          Icons.videocam_rounded,
                          'Video',
                          const Color(0xFF00A5F4),
                          () => _pickFile('video'),
                          theme),
                      const SizedBox(width: 20),
                      _buildFileOption(
                          Icons.audiotrack_rounded,
                          'Audio',
                          const Color(0xFFFF8A34),
                          () => _pickFile('audio'),
                          theme),
                      const SizedBox(width: 20),
                      _buildFileOption(Icons.location_on_rounded, 'Location',
                          const Color(0xFF1B903E), _pickLocation, theme),
                      const SizedBox(width: 20),
                      _buildFileOption(Icons.person_add_rounded, 'Contact',
                          const Color(0xFF00A3FF), _pickContact, theme),
                      const SizedBox(width: 20),
                      _buildFileOption(Icons.link_rounded, 'Link',
                          const Color(0xFFFFCC00), _pickLink, theme),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickLink() async {
    Navigator.pop(context);
    final theme = Theme.of(context);
    final TextEditingController linkController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.link_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            const Text('Send Link'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter or paste the URL below:',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            TextField(
              controller: linkController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'https://example.com',
                prefixIcon: const Icon(Icons.language_rounded, size: 20),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: TextStyle(color: theme.colorScheme.onSurface)),
          ),
          ElevatedButton(
            onPressed: () {
              final url = linkController.text.trim();
              if (url.isNotEmpty) {
                // Prepend https:// if missing
                String finalUrl = url;
                if (!url.startsWith('http://') && !url.startsWith('https://')) {
                  finalUrl = 'https://$url';
                }
                _messageController.text = finalUrl;
                _sendTextMessage();
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFile(String type, {bool pop = true}) async {
    if (_isSending) return;
    if (pop && mounted) Navigator.pop(context);
    try {
      if (type == 'image' || type == 'camera') {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: type == 'image' ? ImageSource.gallery : ImageSource.camera,
        );
        if (pickedFile != null) {
          _sendMediaMessage(File(pickedFile.path), 'image');
        }
      } else {
        FilePickerResult? result;
        if (type == 'video') {
          result = await FilePicker.platform.pickFiles(type: FileType.video);
        } else if (type == 'audio') {
          result = await FilePicker.platform.pickFiles(type: FileType.audio);
        } else {
          result = await FilePicker.platform.pickFiles(type: FileType.any);
        }

        if (result != null && result.files.single.path != null) {
          final singleFile = result.files.single;
          final sizeInBytes = singleFile.size;
          String sizeStr = '';
          if (sizeInBytes < 1024) {
            sizeStr = '$sizeInBytes B';
          } else if (sizeInBytes < 1024 * 1024) {
            sizeStr = '${(sizeInBytes / 1024).toStringAsFixed(1)} KB';
          } else {
            sizeStr = '${(sizeInBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
          }

          final metadata = {
            'name': singleFile.name,
            'size': sizeStr,
            'type': singleFile.extension?.toUpperCase() ?? 'FILE',
          };

          _sendMediaMessage(
              File(singleFile.path!), type == 'any' ? 'file' : type,
              metadata: jsonEncode(metadata));
        }
      }
    } catch (e) {
      debugPrint('Pick file error: $e');
    }
  }

  Future<void> _pickLocation() async {
    if (_isSending) return;
    Navigator.pop(context);
    try {
      bool serviceEnabled;
      LocationPermission permission;

      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Location services are disabled.')));
        }
        return;
      }

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Location permissions are denied.')));
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Location permissions are permanently denied.')));
        }
        return;
      }

      Position position = await Geolocator.getCurrentPosition();
      final locationData = {
        'lat': position.latitude,
        'lng': position.longitude,
        'address': 'Current Location',
      };

      await _sendJsonMessage(jsonEncode(locationData), 'location');
    } catch (e) {
      debugPrint('Pick location error: $e');
    }
  }

  Future<void> _pickContact() async {
    if (_isSending) return;
    Navigator.pop(context);
    try {
      if (await FlutterContacts.permissions.has(PermissionType.read)) {
        final contactId = await FlutterContacts.native.showPicker();
        if (contactId != null) {
          final fullContact = await FlutterContacts.get(contactId,
              properties: {ContactProperty.phone});
          if (fullContact != null) {
            final contactData = {
              'name': fullContact.displayName,
              'phones': fullContact.phones.map((p) => p.number).toList(),
            };
            await _sendJsonMessage(jsonEncode(contactData), 'contact');
          }
        }
      } else {
        await FlutterContacts.permissions.request(PermissionType.read);
        if (await FlutterContacts.permissions.has(PermissionType.read)) {
          return _pickContact();
        }
      }
    } catch (e) {
      debugPrint('Pick contact error: $e');
    }
  }

  Future<void> _sendJsonMessage(String json, String type) async {
    if (_isSending) return;
    setState(() => _isSending = true);
    _playSendSound();
    try {
      await ref.read(chatRepositoryProvider).sendGroupMessage(
            senderId: _currentUserId,
            groupId: widget.groupId,
            text: json,
            fileType: type,
            replyTo: _replyMessage?.id,
            replyText: _replyMessage?.text,
          );
      setState(() => _replyMessage = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Widget _buildFileOption(IconData icon, String label, Color color,
      VoidCallback onTap, ThemeData theme) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _leaveGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Group?'),
        content:
            const Text('You will no longer receive messages from this group.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(chatRepositoryProvider)
          .leaveGroup(widget.groupId, _currentUserId);
      if (mounted) {
        Navigator.pop(context); // Go back from group chat
      }
    }
  }

  void _navigateToGroupInfo() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GroupInfoScreen(groupId: widget.groupId),
      ),
    );
  }

  void _showMessageOptions(Message message) {
    final theme = Theme.of(context);
    final isMe = message.senderId == _currentUserId;

    showModalBottomSheet(
      context: context,
      
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading:
                  Icon(Icons.copy_rounded, color: theme.colorScheme.onSurface),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: message.text));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message copied to clipboard')),
                );
              },
            ),
            ListTile(
              leading:
                  Icon(Icons.reply_rounded, color: theme.colorScheme.onSurface),
              title: Text('Reply',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyMessage = message);
              },
            ),
            if (isMe && message.mediaUrl == null && !message.isDeleted)
              ListTile(
                leading: Icon(Icons.edit_rounded,
                    color: theme.colorScheme.onSurface),
                title: Text('Edit',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface)),
                onTap: () {
                  Navigator.pop(ctx);
                  _messageController.text = message.text;
                  setState(() {
                    _editingMessage = message;
                    _replyMessage = null; // Clear reply when editing
                  });
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              title: const Text('Delete for me',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent)),
              onTap: () async {
                Navigator.pop(ctx);
                // Instantly remove from UI
                setState(() => _locallyDeletedIds.add(message.id));
                try {
                  await ref
                      .read(chatRepositoryProvider)
                      .hardDeleteMessage(message.id);
                } catch (e) {
                  // Restore on failure
                  setState(() => _locallyDeletedIds.remove(message.id));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to delete: $e')));
                  }
                }
              },
            ),
            if (isMe || _userRole == 'admin')
              ListTile(
                leading: const Icon(Icons.delete_forever_rounded,
                    color: Colors.redAccent),
                title: Text(
                    _userRole == 'admin' && !isMe
                        ? 'Delete (as Admin)'
                        : 'Delete for everyone',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent)),
                onTap: () async {
                  Navigator.pop(ctx);
                  // Instantly remove from UI
                  setState(() => _locallyDeletedIds.add(message.id));
                  try {
                    await ref
                        .read(chatRepositoryProvider)
                        .deleteMessage(message.id);
                  } catch (e) {
                    // Restore on failure
                    setState(() => _locallyDeletedIds.remove(message.id));
                    if (mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text('Failed: $e')));
                    }
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplySnippet(
      Message message, bool isMe, bool isDark, ThemeData theme) {
    if (message.replyText == null) return const SizedBox.shrink();
    final replyText = message.replyText!;
    final isUrl = replyText.startsWith('http');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.1)
            : (isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.grey.withValues(alpha: 0.1)),
        borderRadius: BorderRadius.circular(8),
        border: Border(
            left: BorderSide(
                color: isMe ? Colors.white70 : theme.colorScheme.primary,
                width: 3)),
      ),
      child: isUrl
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: CachedNetworkImage(
                    imageUrl: replyText,
                    width: 30,
                    height: 40,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) => const Icon(
                        Icons.image_not_supported,
                        size: 20,
                        color: Colors.grey),
                  ),
                ),
                const SizedBox(width: 8),
                Text('Story',
                    style: TextStyle(
                        fontSize: 11,
                        color: isMe
                            ? Colors.white70
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                        fontStyle: FontStyle.italic)),
              ],
            )
          : Text(
              replyText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11,
                  color: isMe
                      ? Colors.white70
                      : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  fontStyle: FontStyle.italic),
            ),
    );
  }

  Color _getSenderColor(String name) {
    final colors = [
      const Color(0xFF3B82F6), // Blue
      const Color(0xFF10B981), // Green
      const Color(0xFFF59E0B), // Amber
      const Color(0xFF8B5CF6), // Violet
      const Color(0xFFEC4899), // Pink
      const Color(0xFF06B6D4), // Cyan
      const Color(0xFFF43F5E), // Rose
    ];
    return colors[name.hashCode.abs() % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 62,
        titleSpacing: 0,
        leading: const LinkaBackButton(),
        title: InkWell(
          onTap: _navigateToGroupInfo,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.2),
                  backgroundImage: widget.groupImage != null
                      ? NetworkImage(widget.groupImage!)
                      : null,
                  child: widget.groupImage == null
                      ? Icon(Icons.group_rounded,
                          color: theme.colorScheme.primary, size: 20)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.groupName,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: theme.colorScheme.onSurface,
                            letterSpacing: -0.5),
                      ),
                      Text(
                        _typingUsers.isEmpty
                            ? 'tap for group info'
                            : '${_typingUsers.join(", ")} is typing...',
                        style: TextStyle(
                            fontSize: 11,
                            color: _typingUsers.isEmpty
                                ? theme.colorScheme.onSurface
                                    .withValues(alpha: 0.5)
                                : theme.colorScheme.primary,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {
              HapticFeedback.mediumImpact();
              _showMoreOptions();
            },
          ),
        ],
      ),
      body: ChatBackground(
        child: Column(
          children: [
            const PromotedAdsTicker(),
            // Messages list
            Expanded(
              child: StreamBuilder<List<Message>>(
                stream: _messagesStream,
                builder: (context, snapshot) {
                  // Show loading only on very first build before any data arrives
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  // Treat errors as empty — prevents red error screens
                  if (snapshot.hasError) {
                    debugPrint('Group StreamBuilder error: ${snapshot.error}');
                  }
                  return ValueListenableBuilder<List<PendingMessage>>(
                    valueListenable: OfflineMessageQueue.instance.pending,
                    builder: (context, pending, child) {
                      // Only show messages that haven't been deleted locally
                      final messages = (snapshot.data ?? [])
                          .where((m) =>
                              !_locallyDeletedIds.contains(m.id.toString()))
                          .toList();

                      // Prepend pending (offline-queued) messages for this group
                      final gId = 'group_${widget.groupId}';
                      final pendingMsgs = pending
                          .where((p) => p.conversationId == gId)
                          .map((p) => Message(
                                id: p.id,
                                senderId: p.senderId,
                                receiverId: null,
                                conversationId: gId,
                                text: p.text ?? '',
                                timestamp: p.timestamp,
                                isSeen: false,
                                mediaType: p.fileType,
                                isPending: true,
                                fileName: p.filePath?.split('/').last,
                              ))
                          .toList();

                      final allItems = [
                        ...pendingMsgs,
                        ...messages,
                        ..._sessionAds
                      ];
                      // Sort descending by timestamp
                      allItems.sort((a, b) {
                        final timeA = a is Message
                            ? a.timestamp
                            : (a as Map<String, dynamic>)['timestamp']
                                as DateTime;
                        final timeB = b is Message
                            ? b.timestamp
                            : (b as Map<String, dynamic>)['timestamp']
                                as DateTime;
                        return timeB.compareTo(timeA);
                      });

                      return ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        itemCount: allItems.length,
                        itemBuilder: (context, index) {
                          final item = allItems[index];

                          if (item is Map<String, dynamic> &&
                              item['is_ad'] == true) {
                            return PromotedAdWidget(
                                ad: item, disableRotation: true);
                          }

                          final message = item as Message;
                          final isMe = message.senderId == _currentUserId;

                          // Grouping logic: check if the next (older) message is from the same sender
                          // SKIP ads when checking neighbors
                          bool isLastInBlock = index == 0 ||
                              allItems[index - 1] is! Message ||
                              (allItems[index - 1] as Message).senderId !=
                                  message.senderId;

                          bool isFirstInBlock = index == allItems.length - 1 ||
                              allItems[index + 1] is! Message ||
                              (allItems[index + 1] as Message).senderId !=
                                  message.senderId;

                          if (!isFirstInBlock &&
                              allItems[index + 1] is Message) {
                            final prevMsg = allItems[index + 1] as Message;
                            if (message.timestamp
                                    .difference(prevMsg.timestamp)
                                    .inMinutes >=
                                2) {
                              isFirstInBlock = true;
                            }
                          }

                          if (!isLastInBlock &&
                              allItems[index - 1] is Message) {
                            final nextMsg = allItems[index - 1] as Message;
                            if (nextMsg.timestamp
                                    .difference(message.timestamp)
                                    .inMinutes >=
                                2) {
                              isLastInBlock = true;
                            }
                          }

                          // In reverse list, "first" means higher index (oldest).
                          final bool showHeader = !isMe && isFirstInBlock;
                          final bool showAvatar = !isMe && isFirstInBlock;

                          // Date separator logic
                          bool showDateSeparator = false;
                          if (index == allItems.length - 1) {
                            showDateSeparator = true;
                          } else {
                            final prevItem = allItems[index + 1];
                            if (prevItem is Message) {
                              final currentDate = message.timestamp;
                              final prevDate = prevItem.timestamp;
                              if (currentDate.year != prevDate.year ||
                                  currentDate.month != prevDate.month ||
                                  currentDate.day != prevDate.day) {
                                showDateSeparator = true;
                              }
                            }
                          }
                          final messageWidget = VisibilityDetector(
                            key: Key('group_msg_${message.id}'),
                            onVisibilityChanged: (info) {
                              if (info.visibleFraction > 0.5 &&
                                  !isMe &&
                                  !message.isPending) {
                                _markAsSeen(message.timestamp);
                              }
                            },
                            child: GestureDetector(
                              onLongPress: () {
                                if (message.isPending) return;
                                HapticFeedback.heavyImpact();
                                _showMessageOptions(message);
                              },
                              child: FutureBuilder<Map<String, dynamic>?>(
                                future: _getSenderProfile(message.senderId),
                                builder: (context, profileSnap) {
                                  final senderName =
                                      profileSnap.data?['username'] ?? 'User';
                                  final senderColor =
                                      _getSenderColor(senderName);

                                  return Padding(
                                    padding: EdgeInsets.only(
                                        bottom: isLastInBlock ? 12 : 2),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment: isMe
                                          ? MainAxisAlignment.end
                                          : MainAxisAlignment.start,
                                      children: [
                                        if (!isMe)
                                          SizedBox(
                                            width: 36,
                                            child: showAvatar
                                                ? Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            right: 8, top: 2),
                                                    child: GestureDetector(
                                                      onTap: () {
                                                        if (profileSnap.data?[
                                                                'profile_image'] !=
                                                            null) {
                                                          Navigator.push(
                                                            context,
                                                            MaterialPageRoute(
                                                              builder: (_) =>
                                                                  FullScreenImageViewer(
                                                                imageUrl: profileSnap
                                                                        .data![
                                                                    'profile_image'],
                                                              ),
                                                            ),
                                                          );
                                                        }
                                                      },
                                                      child: CircleAvatar(
                                                        radius: 14,
                                                        backgroundColor:
                                                            theme.brightness ==
                                                                    Brightness
                                                                        .dark
                                                                ? const Color(
                                                                    0xFF1E293B)
                                                                : Colors
                                                                    .grey[200],
                                                        backgroundImage: profileSnap
                                                                        .data?[
                                                                    'profile_image'] !=
                                                                null
                                                            ? NetworkImage(
                                                                profileSnap
                                                                        .data![
                                                                    'profile_image'])
                                                            : null,
                                                        child: profileSnap
                                                                        .data?[
                                                                    'profile_image'] ==
                                                                null
                                                            ? const Icon(
                                                                Icons.person,
                                                                size: 16,
                                                                color: Colors
                                                                    .white)
                                                            : null,
                                                      ),
                                                    ),
                                                  )
                                                : null,
                                          ),
                                        Container(
                                          constraints: BoxConstraints(
                                              maxWidth: MediaQuery.of(context)
                                                      .size
                                                      .width *
                                                  0.8),
                                          decoration: BoxDecoration(
                                            gradient: isMe
                                                ? LinearGradient(
                                                    colors: [
                                                      theme.colorScheme.primary,
                                                      theme.colorScheme.primary
                                                          .withValues(
                                                              alpha: 0.8),
                                                    ],
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  )
                                                : null,
                                            color: isMe
                                                ? null
                                                : (theme.brightness ==
                                                        Brightness.dark
                                                    ? const Color(0xFF1E293B)
                                                    : Colors.white),
                                            borderRadius: BorderRadius.only(
                                              topLeft: Radius.circular(
                                                  isMe || !isFirstInBlock
                                                      ? 20
                                                      : 4),
                                              topRight: Radius.circular(
                                                  !isMe || !isFirstInBlock
                                                      ? 20
                                                      : 4),
                                              bottomLeft:
                                                  const Radius.circular(20),
                                              bottomRight:
                                                  const Radius.circular(20),
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                    alpha: theme.brightness ==
                                                            Brightness.dark
                                                        ? 0.2
                                                        : 0.05),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                            border: isMe
                                                ? null
                                                : Border.all(
                                                    color: theme
                                                        .colorScheme.onSurface
                                                        .withValues(
                                                            alpha: 0.05),
                                                    width: 0.5,
                                                  ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                          child: Column(
                                            crossAxisAlignment: isMe
                                                ? CrossAxisAlignment.end
                                                : CrossAxisAlignment.start,
                                            children: [
                                              if (showHeader)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 6),
                                                  child: Text(senderName,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        color: senderColor,
                                                        letterSpacing: 0.2,
                                                      )),
                                                ),
                                              if (message.replyText != null)
                                                _buildReplySnippet(
                                                    message,
                                                    isMe,
                                                    theme.brightness ==
                                                        Brightness.dark,
                                                    theme),
                                              if (message.mediaUrl != null)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 8),
                                                  child: _buildMediaMessage(
                                                      message, isMe, theme),
                                                ),
                                              if (!message.isDeleted &&
                                                  message.text.isNotEmpty &&
                                                  message.mediaType != 'file' &&
                                                  message.mediaType != 'any')
                                                Linkify(
                                                  onOpen: (link) =>
                                                      _showLinkConfirmation(
                                                          context, link.url),
                                                  text: message.text,
                                                  style: TextStyle(
                                                    color: isMe
                                                        ? Colors.white
                                                        : theme.colorScheme
                                                            .onSurface,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                    height: 1.3,
                                                  ),
                                                  linkStyle: TextStyle(
                                                      color: isMe
                                                          ? Colors.white
                                                              .withValues(
                                                                  alpha: 0.9)
                                                          : theme.colorScheme
                                                              .primary,
                                                      decoration: TextDecoration
                                                          .underline,
                                                      fontWeight:
                                                          FontWeight.bold),
                                                ),
                                              const SizedBox(height: 6),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    _formatTime(message
                                                        .timestamp
                                                        .toLocal()),
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: (isMe
                                                              ? Colors.white
                                                              : theme
                                                                  .colorScheme
                                                                  .onSurface)
                                                          .withValues(
                                                              alpha: 0.5),
                                                    ),
                                                  ),
                                                  if (isMe) ...[
                                                    const SizedBox(width: 4),
                                                    Icon(
                                                      message.isPending
                                                          ? Icons
                                                              .schedule_rounded
                                                          : (message.isSeen
                                                              ? Icons
                                                                  .done_all_rounded
                                                              : Icons
                                                                  .done_rounded),
                                                      size: 13,
                                                      color: message.isPending
                                                          ? Colors.white
                                                              .withValues(
                                                                  alpha: 0.3)
                                                          : (message.isSeen
                                                              ? Colors.white
                                                              : Colors.white
                                                                  .withValues(
                                                                      alpha:
                                                                          0.6)),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          );

                          if (showDateSeparator) {
                            return Column(
                              children: [
                                _buildDateSeparator(message.timestamp, theme),
                                messageWidget,
                              ],
                            );
                          }
                          return messageWidget;
                        },
                      );
                    },
                  );
                },
              ),
            ),
            // Input area
            _buildInputArea(theme, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaMessage(Message message, bool isMe, ThemeData theme) {
    if (message.mediaType == 'location') return _buildLocationBubble(message);
    if (message.mediaType == 'contact') return _buildContactBubble(message);

    if (message.mediaType == 'file' || message.mediaType == 'any') {
      return ChatDocumentBubble(
        message: message,
        isMe: isMe,
        onOpen: () => _openUrl(
            message.mediaUrl!, message.text.isNotEmpty ? message.text : 'file'),
        onSaveAs: () {
          // Share functionality
        },
      );
    }

    if (message.mediaType == 'image') {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  FullScreenImageViewer(imageUrl: message.mediaUrl!),
            ),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: message.mediaUrl!,
            placeholder: (_, __) => const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      );
    }

    if (message.mediaType == 'video') {
      return ChatVideoPlayer(url: message.mediaUrl!);
    }

    return const SizedBox.shrink();
  }

  Future<void> _openUrl(String url, String fileName) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Opening file...'), duration: Duration(seconds: 1)),
      );
      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}/$fileName';
      await Dio().download(url, path);
      await OpenFilex.open(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open file: $e')),
        );
      }
    }
  }

  Widget _buildInputArea(ThemeData theme, bool isDark) {
    final canMessage =
        !_onlyAdminsCanMessage || _isCreator || _userRole == 'admin';

    if (!canMessage) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: Border(
              top: BorderSide(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.1))),
        ),
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded,
                  size: 16,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
              const SizedBox(width: 8),
              Text(
                'Only admins can send messages',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_showEmoji,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _showEmoji) {
          setState(() => _showEmoji = false);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyMessage != null) _buildReplyPreview(theme),
          if (_editingMessage != null) _buildEditPreview(theme),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, -5)),
              ],
            ),
            child: SafeArea(
              top: false,
              child: _hasRecordedAudio
                  ? Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Colors.redAccent),
                          onPressed: _deleteRecordedAudio,
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.mic_rounded,
                                    color: Color(0xFF6366F1), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text('Voice note recorded',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: _sendRecordedAudio,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  theme.colorScheme.primary,
                                  theme.colorScheme.primary
                                      .withValues(alpha: 0.8)
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                    color: theme.colorScheme.primary
                                        .withValues(alpha: 0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4)),
                              ],
                            ),
                            child: const Icon(Icons.send_rounded,
                                color: Colors.white, size: 22),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(32),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                      _showEmoji
                                          ? Icons.keyboard_rounded
                                          : Icons
                                              .sentiment_satisfied_alt_outlined,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.4),
                                      size: 24),
                                  onPressed: () async {
                                    if (_showEmoji) {
                                      _focusNode.requestFocus();
                                    } else {
                                      final isKeyboardOpen =
                                          MediaQuery.of(context)
                                                  .viewInsets
                                                  .bottom >
                                              0;
                                      _focusNode.unfocus();
                                      if (isKeyboardOpen) {
                                        await Future.delayed(
                                            const Duration(milliseconds: 150));
                                      }
                                    }
                                    if (mounted) {
                                      setState(() => _showEmoji = !_showEmoji);
                                    }
                                  },
                                ),
                                Expanded(
                                  child: TextField(
                                    maxLines: 5,
                                    minLines: 1,
                                    controller: _messageController,
                                    focusNode: _focusNode,
                                    onTap: () {
                                      if (_showEmoji) {
                                        setState(() => _showEmoji = false);
                                      }
                                    },
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface),
                                    onChanged: _onMessageChanged,
                                    onSubmitted: (_) {
                                      _sendTextMessage();
                                      _focusNode
                                          .requestFocus(); // Keep focus for continuous typing
                                    },
                                    textInputAction: TextInputAction.send,
                                    decoration: InputDecoration(
                                      hintText: _isRecording
                                          ? t('recording')
                                          : (_editingMessage != null
                                              ? t('edit_message_hint')
                                              : t('type_message')),
                                      hintStyle: TextStyle(
                                          color: _isRecording
                                              ? Colors.redAccent
                                              : theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.3),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.attach_file_rounded,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.4),
                                      size: 22),
                                  onPressed: _pickAnyFile,
                                ),
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _messageController,
                                  builder: (context, value, child) {
                                    if (value.text.trim().isEmpty) {
                                      return IconButton(
                                        icon: Icon(Icons.camera_alt_outlined,
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.4),
                                            size: 22),
                                        onPressed: () =>
                                            _pickFile('camera', pop: false),
                                      );
                                    }
                                    return const SizedBox.shrink();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        // No loading spinner: stream shows the message instantly
                        const SizedBox(width: 12),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _messageController,
                          builder: (context, value, child) {
                            return _buildActionButtons(theme);
                          },
                        ),
                      ],
                    ),
            ),
          ),
          if (_showEmoji)
            SafeArea(
              top: false,
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.35,
                child: EmojiPicker(
                  onEmojiSelected: (category, emoji) {
                    _messageController.text += emoji.emoji;
                  },
                  onBackspacePressed: () {
                    final text = _messageController.text;
                    if (text.isNotEmpty) {
                      _messageController.text =
                          text.characters.skipLast(1).toString();
                    }
                  },
                  config: Config(
                    height: (MediaQuery.of(context).size.height * 0.35) -
                        60, // Space for controls
                    checkPlatformCompatibility: true,
                    emojiViewConfig: EmojiViewConfig(
                      backgroundColor: theme.scaffoldBackgroundColor,
                      columns: (MediaQuery.of(context).size.width / 50).floor(),
                      emojiSizeMax: 32,
                    ),
                    categoryViewConfig: CategoryViewConfig(
                      backgroundColor: theme.scaffoldBackgroundColor,
                      indicatorColor: theme.colorScheme.primary,
                      iconColorSelected: theme.colorScheme.primary,
                    ),
                    bottomActionBarConfig: BottomActionBarConfig(
                      backgroundColor: theme.scaffoldBackgroundColor,
                      buttonIconColor: theme.colorScheme.onSurface,
                    ),
                    searchViewConfig: SearchViewConfig(
                      backgroundColor: theme.scaffoldBackgroundColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEditPreview(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.1),
        border: const Border(
          left: BorderSide(color: Colors.amber, width: 4),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_rounded, size: 18, color: Colors.amber),
          const SizedBox(width: 12),
          Expanded(
              child: Text('Editing: ${_editingMessage!.text}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface))),
          IconButton(
              onPressed: () {
                _messageController.clear();
                setState(() => _editingMessage = null);
              },
              icon: Icon(Icons.close_rounded,
                  size: 20, color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }

  Widget _buildLocationBubble(Message message) {
    try {
      final data = jsonDecode(message.text);
      final lat = data['lat'] as double;
      final lng = data['lng'] as double;
      final address = data['address'] ?? 'Location';

      return GestureDetector(
        onTap: () async {
          final url =
              'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
          if (await url_launcher.canLaunchUrl(Uri.parse(url))) {
            await url_launcher.launchUrl(Uri.parse(url),
                mode: url_launcher.LaunchMode.externalApplication);
          }
        },
        child: Container(
          width: 250,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.withValues(alpha: 0.1),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child:
                    const Icon(Icons.map_rounded, size: 40, color: Colors.blue),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(address,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('$lat, $lng',
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      return const Text('[Invalid Location Data]',
          style: TextStyle(color: Colors.red));
    }
  }

  Widget _buildContactBubble(Message message) {
    try {
      final theme = Theme.of(context);
      final data = jsonDecode(message.text);
      final name = data['name'] ?? 'Contact';
      final List phones = data['phones'] ?? [];
      final firstPhone = phones.isNotEmpty ? phones.first : '';

      return Container(
        width: 250,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.person, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.white)),
                  if (firstPhone.isNotEmpty)
                    Text(firstPhone,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70)),
                ],
              ),
            ),
            IconButton(
              icon:
                  const Icon(Icons.call_rounded, color: Colors.green, size: 20),
              onPressed: () async {
                if (firstPhone.isNotEmpty) {
                  final url = 'tel:$firstPhone';
                  if (await url_launcher.canLaunchUrl(Uri.parse(url))) {
                    await url_launcher.launchUrl(Uri.parse(url));
                  }
                }
              },
            ),
          ],
        ),
      );
    } catch (e) {
      return const Text('[Invalid Contact Data]',
          style: TextStyle(color: Colors.red));
    }
  }

  Widget _buildReplyPreview(ThemeData theme) {
    final replyText = _replyMessage!.text;
    final isUrl = replyText.startsWith('http');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 4),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.reply_rounded, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: isUrl
                ? Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: CachedNetworkImage(
                          imageUrl: replyText,
                          width: 30,
                          height: 30,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => const Icon(
                            Icons.image_not_supported,
                            size: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Replying to story',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  )
                : Text(
                    'Replying: $replyText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
          ),
          IconButton(
            onPressed: () => setState(() => _replyMessage = null),
            icon: Icon(Icons.close_rounded,
                size: 20, color: theme.colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(ThemeData theme) {
    final bool hasText = _messageController.text.trim().isNotEmpty;

    if (hasText) {
      // Show send button when there's text
      return GestureDetector(
        onTap: () {
          if (_currentUserId.isNotEmpty) {
            _sendTextMessage();
            _focusNode.requestFocus(); // Keep focus for continuous typing
          }
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.primary.withValues(alpha: 0.8)
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: const Icon(Icons.send_rounded, color: Colors.white, size: 22),
        ),
      );
    }

    return GestureDetector(
      onLongPress: _startRecording,
      onLongPressUp: _stopRecording,
      onTap: _isRecording ? _stopRecording : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: _isRecording
              ? const LinearGradient(
                  colors: [Colors.redAccent, Color(0xFFFF6B6B)],
                )
              : LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withValues(alpha: 0.8)
                  ],
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isRecording
              ? [
                  BoxShadow(
                    color: Colors.redAccent.withValues(alpha: 0.5),
                    blurRadius: 12,
                    spreadRadius: 2,
                  )
                ]
              : [
                  BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4)),
                ],
        ),
        child: Icon(_isRecording ? Icons.stop_rounded : Icons.mic_rounded,
            color: Colors.white, size: 22),
      ),
    );
  }

  void _showMoreOptions() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                _buildActionItem(
                  icon: Icons.info_outline_rounded,
                  label: 'Group info',
                  onTap: () {
                    Navigator.pop(ctx);
                    _navigateToGroupInfo();
                  },
                ),
                _buildActionItem(
                  icon: Icons.notifications_off_outlined,
                  label: 'Mute notifications',
                  onTap: () {
                    Navigator.pop(ctx);
                    // TODO: Implement mute
                  },
                ),
                _buildActionItem(
                  icon: Icons.delete_sweep_outlined,
                  label: 'Clear messages',
                  onTap: () {
                    Navigator.pop(ctx);
                    _clearChat();
                  },
                ),
                const Divider(height: 32),
                _buildActionItem(
                  icon: Icons.exit_to_app_rounded,
                  label: 'Exit group',
                  color: Colors.redAccent,
                  onTap: () {
                    Navigator.pop(ctx);
                    _leaveGroup();
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final theme = Theme.of(context);
    return ListTile(
      leading:
          Icon(icon, color: color ?? theme.colorScheme.onSurface, size: 22),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color ?? theme.colorScheme.onSurface,
        ),
      ),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    );
  }

  Future<void> _clearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear chat?'),
        content: const Text('This will delete all messages for you.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Chat cleared')));
      }
    }
  }

  void _showLinkConfirmation(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.security_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Text('Security Warning'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('You are about to open an external link:'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                url,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.blue,
                  fontStyle: FontStyle.italic,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Only open links from people you trust.',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final uri = Uri.parse(url);
              if (await url_launcher.canLaunchUrl(uri)) {
                await url_launcher.launchUrl(uri,
                    mode: url_launcher.LaunchMode.externalApplication);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Open Link'),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return DateFormat('hh:mm a').format(dt.toLocal());
  }

  Widget _buildDateSeparator(DateTime date, ThemeData theme) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(date.year, date.month, date.day);

    String dateText;
    if (messageDate == today) {
      dateText = t('today');
    } else if (messageDate == yesterday) {
      dateText = t('yesterday');
    } else {
      dateText = DateFormat('MMM dd, yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        children: [
          Expanded(
              child: Divider(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.05))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              dateText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                letterSpacing: 0.5,
              ),
            ),
          ),
          Expanded(
              child: Divider(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.05))),
        ],
      ),
    );
  }
}


import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:open_filex/open_filex.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import '../../data/chat_repository.dart';
import 'package:linka_app/shared/widgets/full_screen_image_viewer.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'member_selection_screen.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../shared/widgets/linka_error_widget.dart';

class GroupInfoScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupInfoScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  Map<String, dynamic>? _groupInfo;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _sharedMedia = [];
  String? _userRole;
  String? _errorMessage;

  // Inline edit mode
  late TextEditingController _nameEditController;
  late TextEditingController _descEditController;
  bool _isSavingEdit = false;

  @override
  void initState() {
    super.initState();
    _nameEditController = TextEditingController();
    _descEditController = TextEditingController();
    _loadAll();
  }

  @override
  void dispose() {
    _nameEditController.dispose();
    _descEditController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(chatRepositoryProvider);
      final info = await repo.getGroupInfo(widget.groupId);
      final members = await repo.getGroupMembers(widget.groupId);
      final media = await repo.getGroupSharedMedia(widget.groupId);

      final currentUserId = _supabase.auth.currentUser!.id;
      final myMembership = members
          .firstWhere((m) => m['user_id'] == currentUserId, orElse: () => {});

      if (mounted) {
        setState(() {
          _groupInfo = info;
          _members = members;
          _sharedMedia = media;
          _userRole = myMembership['role'];
          _isLoading = false;
          // Populate edit controllers
          _nameEditController.text = info['name'] ?? '';
          _descEditController.text = info['description'] ?? '';
        });
      }
    } catch (e) {
      debugPrint('Group info load error: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateImage() async {
    if (_userRole != 'admin') return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      try {
        final file = File(picked.path);
        final fileName = '${const Uuid().v4()}_group.jpg';
        final path = 'groups/$fileName';
        await _supabase.storage.from('chat-files').upload(path, file);
        final url = _supabase.storage.from('chat-files').getPublicUrl(path);

        await ref
            .read(chatRepositoryProvider)
            .updateGroup(widget.groupId, groupImage: url);
        _loadAll();
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(t(lang, 'action_failed')
                  .replaceAll('{error}', e.toString()))));
        }
      }
    }
  }

  Future<void> _saveGroupEdit() async {
    if (_isSavingEdit) return;
    final lang = ref.read(languageProvider);
    final name = _nameEditController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t(lang, 'group_name_empty'))));
      return;
    }
    setState(() => _isSavingEdit = true);
    try {
      await ref.read(chatRepositoryProvider).updateGroup(
            widget.groupId,
            name: name,
            description: _descEditController.text.trim(),
          );
      if (mounted) {
        setState(() {
          _isSavingEdit = false;
          _groupInfo = {
            ..._groupInfo!,
            'name': name,
            'description': _descEditController.text.trim(),
          };
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t(lang, 'group_info_updated')),
            backgroundColor: const Color(0xFF22C55E),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSavingEdit = false);
        final lang = ref.read(languageProvider);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                t(lang, 'action_failed').replaceAll('{error}', e.toString()))));
      }
    }
  }

  Future<void> _leaveGroup() async {
    final lang = ref.read(languageProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(lang, 'leave_group')),
        content: Text(t(lang, 'leave_group_confirm')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t(lang, 'cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(lang, 'leave'),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(chatRepositoryProvider)
            .leaveGroup(widget.groupId, _supabase.auth.currentUser!.id);
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(t(lang, 'action_failed')
                  .replaceAll('{error}', e.toString()))));
        }
      }
    }
  }

  Future<void> _removeMember(String userId, String username) async {
    if (_userRole != 'admin') return;
    if (userId == _supabase.auth.currentUser!.id) return;

    final lang = ref.read(languageProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(lang, 'remove_member')),
        content: Text(
            t(lang, 'remove_member_confirm').replaceAll('{name}', username)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t(lang, 'cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(lang, 'remove'),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(chatRepositoryProvider)
            .removeMember(widget.groupId, userId);
        _loadAll();
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(t(lang, 'action_failed')
                  .replaceAll('{error}', e.toString()))));
        }
      }
    }
  }

  Future<void> _promoteMember(String userId, String username) async {
    if (_userRole != 'admin') return;
    final lang = ref.read(languageProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(lang, 'promote_to_admin')),
        content: Text(
            t(lang, 'promote_member_confirm').replaceAll('{name}', username)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t(lang, 'cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(lang, 'promote'),
                style: const TextStyle(color: Color(0xFFFF008A))),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(chatRepositoryProvider)
            .promoteToAdmin(widget.groupId, userId);
        _loadAll();
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(t(lang, 'action_failed')
                  .replaceAll('{error}', e.toString()))));
        }
      }
    }
  }

  Future<void> _disbandGroup() async {
    final lang = ref.read(languageProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(lang, 'disband_group')),
        content: Text(t(lang, 'disband_group_confirm')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t(lang, 'cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(lang, 'disband_group'),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(chatRepositoryProvider).disbandGroup(widget.groupId);
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(t(lang, 'action_failed')
                  .replaceAll('{error}', e.toString()))));
        }
      }
    }
  }

  void _showImage(String url) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => FullScreenImageViewer(imageUrl: url)));
  }

  Future<void> _openFile(Map<String, dynamic> media) async {
    final url = media['media_url'] as String?;
    final type = media['media_type'] as String?;
    if (url == null) return;

    if (type == 'image') {
      _showImage(url);
      return;
    }

    if (type == 'video') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _FullScreenVideoPlayer(url: url),
        ),
      );
      return;
    }

    final lang = ref.read(languageProvider);
    // For docs/audio/other: download then open
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(t(lang, 'opening_file')),
            duration: const Duration(seconds: 1)),
      );
      final dir = await getApplicationDocumentsDirectory();
      final fileName =
          media['file_name'] ?? 'file_${DateTime.now().millisecondsSinceEpoch}';
      final savePath = '${dir.path}/$fileName';

      final encodedUrl = Uri.encodeFull(url);
      await Dio().download(encodedUrl, savePath);
      await OpenFilex.open(savePath);
    } catch (e) {
      if (mounted) {
        final lang = ref.read(languageProvider);
        String errorMsg = e.toString();

        if (e is DioException) {
          if (e.response?.statusCode == 400 || e.response?.statusCode == 404) {
            errorMsg = 'File not found or link has expired';
          } else {
            errorMsg = 'Network error during download';
          }
        } else if (errorMsg.length > 50) {
          errorMsg = 'Failed to open file';
        }

        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${t(lang, 'cannot_open_file')}: $errorMsg'),
          backgroundColor: Colors.red[700],
          duration: const Duration(seconds: 4),
        ));
      }
    }
  }

  Future<void> _inviteUser([String Function(String)? t]) async {
    final existingMemberIds =
        _members.map((m) => m['user_id'] as String).toList();

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MemberSelectionScreen(
          existingMemberIds: existingMemberIds,
          groupId: widget.groupId,
        ),
      ),
    );

    if (result == true) {
      _loadAll(); // Reload if someone was added
      if (mounted) {
        final lang = ref.read(languageProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppTranslations.translate(lang, 'invitation_sent')),
            backgroundColor: const Color(0xFF22C55E),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  String t(AppLanguage lang, String key) =>
      AppTranslations.translate(lang, key);

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          
          elevation: 0,
          leading: const LinkaBackButton(),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null || _groupInfo == null) {
      return Scaffold(
        appBar: AppBar(
          
          elevation: 0,
          leading: const LinkaBackButton(),
        ),
        body: LinkaErrorWidget(
          errorMessage: _errorMessage,
          onRetry: _loadAll,
        ),
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lang = ref.watch(languageProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(theme),
          SliverToBoxAdapter(
            child: Column(
              children: [
                // ── Group Status / Description ──
                _buildStatsRow(),
                const Divider(height: 1, indent: 20, endIndent: 20),

                // ── Shared Media ──
                _buildSectionHeader(
                    t(lang, 'shared_media'), _sharedMedia.length.toString()),
                _buildMediaGrid(lang),
                const SizedBox(height: 20),

                // ── Permissions ──
                _buildPermissions(),
                const SizedBox(height: 20),

                // ── Edit Info Section (Admin Only) ──
                if (_userRole == 'admin') ...[
                  _buildInlineEditSection(theme, isDark, lang),
                  const SizedBox(height: 20),
                ],

                // ── Members ──
                _buildSectionHeader(
                    t(lang, 'group_members'), _members.length.toString(),
                    showAdd: _userRole == 'admin',
                    onAdd: () => _inviteUser((k) => t(lang, k))),
                _buildMembersList(),
                const SizedBox(height: 30),

                _buildLeaveAction(),
                const SizedBox(height: 50),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(ThemeData theme) {
    final lang = ref.watch(languageProvider);
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      leading: const LinkaBackButton(),
      actions: [
        if (_userRole == 'admin')
          IconButton(
            icon: _isSavingEdit
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_rounded,
                    size: 22, color: Color(0xFFFF008A)),
            onPressed: _isSavingEdit ? null : _saveGroupEdit,
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 40),
            Stack(
              children: [
                GestureDetector(
                  onTap: () {
                    if (_groupInfo?['group_image'] != null) {
                      _showImage(_groupInfo!['group_image']);
                    }
                  },
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFF008A).withValues(alpha: 0.2),
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(60),
                      child: _groupInfo?['group_image'] != null
                          ? CachedNetworkImage(
                              imageUrl: _groupInfo!['group_image'],
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: const Color(0xFFFF008A)
                                  .withValues(alpha: 0.1),
                              child: const Icon(Icons.group_rounded,
                                  size: 50, color: Color(0xFFFF008A)),
                            ),
                    ),
                  ),
                ),
                if (_userRole == 'admin')
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _updateImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF008A),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.camera_alt_rounded,
                            size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _groupInfo?['name'] ?? t(lang, 'group_info'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 22,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Inline Edit Section ──────────────────────────────────────────────────────
  Widget _buildInlineEditSection(
      ThemeData theme, bool isDark, AppLanguage lang) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF008A).withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF008A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.edit_rounded,
                    color: Color(0xFFFF008A), size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                t(lang, 'edit_group_info'),
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: Color(0xFFFF008A)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Name field
          TextField(
            controller: _nameEditController,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface),
            decoration: InputDecoration(
              labelText: t(lang, 'group_name'),
              labelStyle:
                  const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.group_rounded,
                  color: Color(0xFFFF008A), size: 20),
              filled: true,
              fillColor: isDark
                  ? const Color(0xFF0F172A).withValues(alpha: 0.5)
                  : Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.08)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: Color(0xFFFF008A), width: 1.5),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 14),
          // Description field
          TextField(
            controller: _descEditController,
            maxLines: 3,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface),
            decoration: InputDecoration(
              labelText: '${t(lang, 'description')} (${t(lang, 'optional')})',
              alignLabelWithHint: true,
              labelStyle:
                  const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Icon(Icons.description_rounded,
                    color: Color(0xFF94A3B8), size: 20),
              ),
              filled: true,
              fillColor: isDark
                  ? const Color(0xFF0F172A).withValues(alpha: 0.5)
                  : Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.08)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: Color(0xFFFF008A), width: 1.5),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 16),
          // Save button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSavingEdit ? null : _saveGroupEdit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF008A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                elevation: 0,
              ),
              child: _isSavingEdit
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(t(lang, 'update_group_info'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    final lang = ref.watch(languageProvider);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_groupInfo?['description'] != null &&
              _groupInfo!['description'].isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _groupInfo!['description'],
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey),
              ),
            ),
          if (_groupInfo?['created_at'] != null)
            Text(
              '${t(lang, 'created_on')} ${_formatDate(_groupInfo!['created_at'])}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, String count,
      {bool showAdd = false, VoidCallback? onAdd}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFF008A).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6)),
                  child: Text(count,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: Color(0xFFFF008A))),
                ),
              ],
            ),
          ),
          if (showAdd)
            IconButton(
              onPressed: onAdd ?? _inviteUser,
              icon: const Icon(Icons.person_add_rounded,
                  color: Color(0xFFFF008A), size: 20),
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }

  Widget _buildMediaGrid(AppLanguage lang) {
    if (_sharedMedia.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Text(t(lang, 'no_media_shared'),
            style: const TextStyle(color: Colors.grey, fontSize: 13)),
      );
    }

    return SizedBox(
      height: 110,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _sharedMedia.length,
        itemBuilder: (context, index) {
          final m = _sharedMedia[index];
          final type = m['media_type'] as String?;
          final url = m['media_url'] as String?;
          final fileName = m['file_name'] as String? ?? '';
          final ext = fileName.contains('.')
              ? fileName.split('.').last.toUpperCase()
              : '';

          Widget content;
          if (type == 'image' && url != null) {
            content = CachedNetworkImage(imageUrl: url, fit: BoxFit.cover);
          } else if (type == 'video') {
            content = _buildFileCard(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              icon: Icons.play_circle_fill_rounded,
              label: 'VIDEO',
            );
          } else if (type == 'audio' || type == 'voice') {
            content = _buildFileCard(
              gradient: const LinearGradient(
                colors: [Color(0xFF6A0572), Color(0xFFBF59CF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              icon: Icons.graphic_eq_rounded,
              label: 'AUDIO',
            );
          } else {
            content = _buildFileCard(
              gradient: _docGradient(ext),
              icon: _docIcon(ext),
              label: ext.isNotEmpty ? ext : 'FILE',
            );
          }

          return GestureDetector(
            onTap: () => _openFile(m),
            child: Container(
              width: 100,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFFFF008A).withValues(alpha: 0.18)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  content,

                  // ── File name strip at bottom ──
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      color: Colors.black.withValues(alpha: 0.55),
                      child: Text(
                        fileName.isNotEmpty
                            ? fileName
                            : (type == 'image'
                                ? 'Photo'
                                : type == 'video'
                                    ? 'Video'
                                    : type == 'audio' || type == 'voice'
                                        ? 'Voice note'
                                        : 'Document'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 9,
                            color: Colors.white,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),

                  // ── Ink ripple on top ──
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _openFile(m),
                        splashColor: Colors.white.withValues(alpha: 0.15),
                        highlightColor: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFileCard({
    required LinearGradient gradient,
    required IconData icon,
    required String label,
  }) {
    return Container(
      decoration: BoxDecoration(gradient: gradient),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 36),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  LinearGradient _docGradient(String ext) {
    switch (ext) {
      case 'PDF':
        return const LinearGradient(
            colors: [Color(0xFFB91C1C), Color(0xFFEF4444)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
      case 'DOC':
      case 'DOCX':
        return const LinearGradient(
            colors: [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
      case 'XLS':
      case 'XLSX':
        return const LinearGradient(
            colors: [Color(0xFF15803D), Color(0xFF22C55E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
      case 'PPT':
      case 'PPTX':
        return const LinearGradient(
            colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
      case 'ZIP':
      case 'RAR':
        return const LinearGradient(
            colors: [Color(0xFF374151), Color(0xFF6B7280)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
      default:
        return const LinearGradient(
            colors: [Color(0xFF4F46E5), Color(0xFF7F66FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight);
    }
  }

  IconData _docIcon(String ext) {
    switch (ext) {
      case 'PDF':
        return Icons.picture_as_pdf_rounded;
      case 'DOC':
      case 'DOCX':
        return Icons.description_rounded;
      case 'XLS':
      case 'XLSX':
        return Icons.table_chart_rounded;
      case 'PPT':
      case 'PPTX':
        return Icons.slideshow_rounded;
      case 'ZIP':
      case 'RAR':
        return Icons.folder_zip_rounded;
      case 'TXT':
        return Icons.text_snippet_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  Widget _buildMembersList() {
    final lang = ref.watch(languageProvider);
    return ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _members.length,
      itemBuilder: (context, index) {
        final m = _members[index];
        final dynamic profilesData = m['profiles'];
        final profile = (profilesData is List && profilesData.isNotEmpty)
            ? profilesData.first as Map<String, dynamic>
            : profilesData as Map<String, dynamic>?;

        final isAdmin = m['role'] == 'admin';
        return ListTile(
          onTap: () {
            if (profile?['profile_image'] != null) {
              _showImage(profile!['profile_image']);
            }
          },
          onLongPress: () async {
            if (_userRole != 'admin' || isAdmin) return;
            final choice = await showModalBottomSheet<String>(
              context: context,
              builder: (context) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.verified_user_rounded,
                          color: Colors.blue),
                      title: Text(t(lang, 'promote_to_admin')),
                      onTap: () => Navigator.pop(context, 'promote'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.person_remove_rounded,
                          color: Colors.red),
                      title: Text(t(lang, 'remove_member')),
                      onTap: () => Navigator.pop(context, 'remove'),
                    ),
                  ],
                ),
              ),
            );

            if (choice == 'promote') {
              _promoteMember(m['user_id'], profile?['username'] ?? 'User');
            } else if (choice == 'remove') {
              _removeMember(m['user_id'], profile?['username'] ?? 'User');
            }
          },
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: CircleAvatar(
            backgroundImage: profile?['profile_image'] != null
                ? NetworkImage(profile!['profile_image'])
                : null,
            child: profile?['profile_image'] == null
                ? const Icon(Icons.person)
                : null,
          ),
          title: Text(profile?['username'] ?? 'User',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: isAdmin
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF008A).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(t(lang, 'admin'),
                      style: const TextStyle(
                          color: Color(0xFFFF008A),
                          fontSize: 10,
                          fontWeight: FontWeight.w900)),
                )
              : null,
        );
      },
    );
  }

  Widget _buildLeaveAction() {
    final lang = ref.watch(languageProvider);
    final isCreator =
        _groupInfo?['creator_id'] == _supabase.auth.currentUser!.id;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ListTile(
            onTap: _leaveGroup,
            tileColor: Colors.red.withValues(alpha: 0.1),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            leading: const Icon(Icons.exit_to_app_rounded, color: Colors.red),
            title: Text(t(lang, 'leave_group'),
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.w800)),
          ),
        ),
        if (isCreator) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ListTile(
              onTap: _disbandGroup,
              tileColor: Colors.red.withValues(alpha: 0.2),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              leading:
                  const Icon(Icons.delete_forever_rounded, color: Colors.red),
              title: Text(t(lang, 'disband_group'),
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildPermissions() {
    if (_userRole != 'admin') return const SizedBox.shrink();

    final onlyAdmins = _groupInfo?['only_admins_can_message'] ?? false;

    final lang = ref.watch(languageProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
          child: Text(t(lang, 'permissions'),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(t(lang, 'only_admins_message'),
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(t(lang, 'only_admins_message_desc'),
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          trailing: Switch(
            value: onlyAdmins,
            activeThumbColor: const Color(0xFFFF008A),
            onChanged: (val) async {
              try {
                await ref.read(chatRepositoryProvider).updateGroup(
                      widget.groupId,
                      onlyAdminsCanMessage: val,
                    );
                _loadAll();
              } catch (e) {
                if (mounted) {
                  final lang = ref.read(languageProvider);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(t(lang, 'action_failed')
                          .replaceAll('{error}', e.toString()))));
                }
              }
            },
          ),
        ),
        const Divider(height: 1, indent: 20, endIndent: 20),
      ],
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}

// ── Full Screen Video Player for group info ──────────────────────────────────
class _FullScreenVideoPlayer extends StatefulWidget {
  final String url;
  const _FullScreenVideoPlayer({required this.url});

  @override
  State<_FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<_FullScreenVideoPlayer> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            _initialized = true;
            _isPlaying = true;
          });
          _controller.play();
          _controller.setLooping(true);
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: _initialized
            ? GestureDetector(
                onTap: () {
                  setState(() {
                    _isPlaying = !_isPlaying;
                    _isPlaying ? _controller.play() : _controller.pause();
                  });
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AspectRatio(
                      aspectRatio: _controller.value.aspectRatio,
                      child: VideoPlayer(_controller),
                    ),
                    if (!_isPlaying)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.play_arrow_rounded,
                            color: Colors.white, size: 40),
                      ),
                  ],
                ),
              )
            : const CircularProgressIndicator(color: Colors.white),
      ),
    );
  }
}


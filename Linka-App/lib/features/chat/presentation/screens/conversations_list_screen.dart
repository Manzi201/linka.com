 import 'dart:async'; 
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chat_screen.dart';
import 'group_chat_screen.dart';
import 'create_group_screen.dart';
import 'call_history_screen.dart';
import 'chat_settings_screen.dart';
import '../../../social/presentation/screens/people_screen.dart';
import '../../data/chat_repository.dart';
import '../../domain/conversation.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../shared/widgets/promoted_ads_ticker.dart';

class ConversationsListScreen extends ConsumerStatefulWidget {
  const ConversationsListScreen({super.key});

  @override
  ConsumerState<ConversationsListScreen> createState() =>
      _ConversationsListScreenState();
}

class _ConversationsListScreenState
    extends ConsumerState<ConversationsListScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _supabase = Supabase.instance.client;
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<Map<String, dynamic>> _pendingInvitations = [];
  final Set<String> _archivedItemIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadPendingInvitations();
    _loadArchivedConversations();
  }

  Future<void> _loadArchivedConversations() async {
    final prefs = await SharedPreferences.getInstance();
    final archived = prefs.getStringList('archived_chats') ?? [];
    if (mounted) {
      setState(() {
        _archivedItemIds.addAll(archived);
      });
    }
  }

  Future<void> _toggleArchive(String itemId) async {
    final prefs = await SharedPreferences.getInstance();
    if (_archivedItemIds.contains(itemId)) {
      _archivedItemIds.remove(itemId);
    } else {
      _archivedItemIds.add(itemId);
    }
    await prefs.setStringList('archived_chats', _archivedItemIds.toList());
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  // Delete helper removed since it's in repo

  Future<void> _loadPendingInvitations() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final invites =
          await ref.read(chatRepositoryProvider).getPendingInvitations(userId);
      if (mounted) setState(() => _pendingInvitations = invites);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      return Scaffold(body: Center(child: Text(t('please_login'))));
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await _loadPendingInvitations();
            return ref.refresh(conversationsStreamProvider(userId).future);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                color: Colors.transparent,
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(
                        'assets/logo/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 8),
                    RichText(
                      text: TextSpan(
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          letterSpacing: -0.8,
                        ),
                        children: const [
                          TextSpan(
                            text: 'Link',
                            style: TextStyle(color: Color(0xFF007AFF)),
                          ),
                          TextSpan(
                            text: 'a',
                            style: TextStyle(color: Color(0xFFFF7A00)),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.person_add_alt_1_outlined,
                          color: theme.colorScheme.onSurface, size: 24),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CreateGroupScreen()),
                      ),
                      tooltip: t('create_group'),
                    ),
                    IconButton(
                      icon: Icon(Icons.call_rounded,
                          color: theme.colorScheme.onSurface, size: 22),
                      onPressed: () {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const CallHistoryScreen()));
                      },
                      tooltip: t('calls'),
                    ),
                    IconButton(
                      icon: Icon(Icons.settings_outlined,
                          color: theme.colorScheme.onSurface, size: 22),
                      onPressed: () {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ChatSettingsScreen()));
                      },
                      tooltip: t('settings'),
                    ),
                  ],
                ),
              ),
              const PromotedAdsTicker(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) {
                    if (v.toLowerCase() != _searchQuery) {
                      setState(() => _searchQuery = v.toLowerCase());
                    }
                  },
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface),
                  decoration: InputDecoration(
                    hintText: t('search_conversations'),
                    hintStyle: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.4),
                        fontSize: 15,
                        fontWeight: FontWeight.w600),
                    prefixIcon: Icon(Icons.search_rounded,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.4),
                        size: 22),
                    filled: true,
                    fillColor:
                        theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 4),
              if (_pendingInvitations.isNotEmpty)
                GestureDetector(
                  onTap: _showPendingInvitations,
                  child: Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFFF008A), Color(0xFFFF5CB8)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.group_add_rounded,
                            color: Colors.white, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _pendingInvitations.length == 1
                                ? t('pending_group_invitation').replaceAll(
                                    '{count}',
                                    _pendingInvitations.length.toString())
                                : t('pending_group_invitations').replaceAll(
                                    '{count}',
                                    _pendingInvitations.length.toString()),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12),
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            color: Colors.white70, size: 14),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorSize: TabBarIndicatorSize.label,
                indicatorColor: theme.colorScheme.primary,
                dividerColor: Colors.transparent,
                labelColor: isDark ? Colors.white : Colors.black,
                unselectedLabelColor:
                    theme.colorScheme.onSurface.withValues(alpha: 0.4),
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                unselectedLabelStyle:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                tabs: [
                  Tab(text: t('all')),
                  Tab(text: t('groups')),
                  Tab(text: t('broadcast')),
                  Tab(text: t('archived')),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildUnifiedTab(userId, isDark, theme),
                    _buildGroupsOnlyTab(userId, isDark, theme),
                    _buildBroadcastTab(userId, isDark, theme),
                    _buildArchivedOnlyTab(userId, isDark, theme),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupsOnlyTab(String userId, bool isDark, ThemeData theme) {
    final groupsAsync = ref.watch(userGroupsStreamProvider(userId));

    return groupsAsync.when(
        data: (groups) {
          final items =
              groups.where((g) => !_archivedItemIds.contains(g['id'])).toList();

          final filtered = _searchQuery.isEmpty
              ? items
              : items
                  .where((g) => (g['name'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(_searchQuery))
                  .toList();

          if (filtered.isEmpty) return _buildEmptyState();

          return ListView.builder(
            itemCount: filtered.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            physics: const BouncingScrollPhysics(),
            itemBuilder: (context, index) {
              final group = filtered[index];
              return GestureDetector(
                onLongPress: () => _showChatOptions(group['id'], true),
                child: _buildGroupTile(group),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) {
          debugPrint('Groups tab error: $err');
          return _buildEmptyState();
        },
      );
  }


  Widget _buildBroadcastTab(String userId, bool isDark, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.campaign_outlined,
              size: 64,
              color: theme.colorScheme.primary.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text(
            _t('broadcast_coming_soon'),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArchivedOnlyTab(String userId, bool isDark, ThemeData theme) {
    final directAsync = ref.watch(conversationsStreamProvider(userId));
    final groupsAsync = ref.watch(userGroupsStreamProvider(userId));

    if (directAsync.isLoading || groupsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final directItems = directAsync.value ?? [];
    final groupItems = groupsAsync.value ?? [];

    final archivedDirect = directItems
        .where((c) {
          final otherId = c.participantIds
              .firstWhere((id) => id != userId, orElse: () => '');
          return otherId.isNotEmpty && _archivedItemIds.contains(otherId);
        })
        .map((c) =>
            {'data': c, 'type': 'direct', 'timestamp': c.lastMessageTimestamp})
        .toList();

    final archivedGroups = groupItems
        .where((g) => _archivedItemIds.contains(g['id']))
        .map((g) => {
              'data': g,
              'type': 'group',
              'timestamp':
                  DateTime.tryParse(g['timestamp']?.toString() ?? '') ??
                      DateTime(2000)
            })
        .toList();

    final allItems = [...archivedDirect, ...archivedGroups];
    allItems.sort((a, b) =>
        (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime));

    if (allItems.isEmpty) {
      return Center(
        child: Text(
          _t('no_archived_chats'),
          style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
        ),
      );
    }

    return ListView.builder(
      itemCount: allItems.length,
      padding: const EdgeInsets.symmetric(vertical: 8),
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final item = allItems[index];
        final isGroup = item['type'] == 'group';

        if (isGroup) {
          final groupData = item['data'] as Map<String, dynamic>;
          return GestureDetector(
            onLongPress: () => _showChatOptions(groupData['id'], true),
            child: _buildGroupTile(groupData),
          );
        } else {
          final Conversation conv = item['data'] as Conversation;
          final otherId = conv.participantIds
              .firstWhere((id) => id != userId, orElse: () => '');
          if (otherId.isEmpty) return const SizedBox.shrink();
          return GestureDetector(
            onLongPress: () => _showChatOptions(otherId, false),
            child: _buildChatTileWithProfile(conv, userId),
          );
        }
      },
    );
  }

  Widget _buildUnifiedTab(String userId, bool isDark, ThemeData theme) {
    final directAsync = ref.watch(conversationsStreamProvider(userId));
    final groupsAsync = ref.watch(userGroupsStreamProvider(userId));

    if (directAsync.isLoading || groupsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final directItems = directAsync.value ?? [];
    final groupItems = groupsAsync.value ?? [];

    // Merge and mark types
    final List<Map<String, dynamic>> allItems = [];
    for (var item in directItems) {
      final otherId = item.participantIds
          .firstWhere((id) => id != userId, orElse: () => '');
      if (otherId.isNotEmpty && !_archivedItemIds.contains(otherId)) {
        allItems.add({
          'data': item,
          'type': 'direct',
          'timestamp': item.lastMessageTimestamp
        });
      }
    }
    for (var item in groupItems) {
      if (item['id'] != null && !_archivedItemIds.contains(item['id'])) {
        allItems.add({
          'data': item,
          'type': 'group',
          'timestamp': DateTime.tryParse(item['timestamp']?.toString() ?? '') ??
              DateTime(2000)
        });
      }
    }

    // Filter by search
    final filtered = _searchQuery.isEmpty
        ? allItems
        : allItems.where((item) {
            if (item['type'] == 'direct') {
              return (item['data'] as Conversation)
                      .lastMessage
                      ?.toLowerCase()
                      .contains(_searchQuery) ??
                  false;
            } else {
              final name =
                  (item['data']['name'] ?? '').toString().toLowerCase();
              return name.contains(_searchQuery);
            }
          }).toList();

    // Sort: Pinned first, then by timestamp
    filtered.sort((a, b) {
      final pA = a['type'] == 'direct'
          ? (a['data'] as Conversation).isPinned
          : (a['data']['is_pinned'] as bool? ?? false);
      final pB = b['type'] == 'direct'
          ? (b['data'] as Conversation).isPinned
          : (b['data']['is_pinned'] as bool? ?? false);

      if (pA && !pB) return -1;
      if (!pA && pB) return 1;
      return (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime);
    });

    if (filtered.isEmpty) return _buildEmptyState();

    return ListView.builder(
      itemCount: filtered.length,
      padding: const EdgeInsets.symmetric(vertical: 8),
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final item = filtered[index];
        final isGroup = item['type'] == 'group';

        if (isGroup) {
          final groupData = item['data'] as Map<String, dynamic>;
          final isPinned = groupData['is_pinned'] as bool? ?? false;
          return GestureDetector(
            onLongPress: () =>
                _showChatOptions(groupData['id'], true, isPinned: isPinned),
            child: _buildGroupTile(groupData),
          );
        } else {
          final Conversation conv = item['data'] as Conversation;
          final otherId = conv.participantIds.firstWhere((id) => id != userId);
          return GestureDetector(
            onLongPress: () => _showChatOptions(otherId, false,
                isPinned: conv.isPinned, convId: conv.id),
            child: _buildChatTileWithProfile(conv, userId),
          );
        }
      },
    );
  }

  void _showChatOptions(String itemId, bool isGroup,
      {bool isPinned = false, String? convId}) {
    final isArchived = _archivedItemIds.contains(itemId);
    final userId = _supabase.auth.currentUser?.id;

    showModalBottomSheet(
      context: context,
      
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading:
                  Icon(isPinned ? Icons.push_pin : Icons.push_pin_outlined),
              title: Text(isPinned ? 'Unpin' : 'Pin'),
              onTap: () async {
                Navigator.pop(context);
                if (userId == null) return;

                if (isGroup) {
                  await ref
                      .read(chatRepositoryProvider)
                      .togglePinGroup(itemId, userId, !isPinned);
                } else {
                  // For direct chat, we need the conversation ID or the participant ID toggle logic
                  final cId = convId ??
                      (userId.compareTo(itemId) < 0
                          ? '${userId}_$itemId'
                          : '${itemId}_$userId');
                  await ref
                      .read(chatRepositoryProvider)
                      .togglePinConversation(cId, userId, !isPinned);
                }
              },
            ),
            ListTile(
              leading: Icon(isArchived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined),
              title: Text(isArchived ? 'Unarchive' : 'Archive'),
              onTap: () {
                Navigator.pop(context);
                _toggleArchive(itemId);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              title: const Text('Delete Conversation',
                  style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmation(itemId, isGroup);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(String itemId, bool isGroup) {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('delete_conversation')),
        content: Text(isGroup
            ? _t('delete_group_confirmation')
            : _t('delete_chat_confirmation')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_t('cancel')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              if (isGroup) {
                await ref
                    .read(chatRepositoryProvider)
                    .deleteGroupConversation(itemId);
              } else {
                await ref
                    .read(chatRepositoryProvider)
                    .deleteConversation(userId, itemId);
              }
              // Optionally, remove from archived if it was archived
              if (_archivedItemIds.contains(itemId)) {
                setState(() {
                  _archivedItemIds.remove(itemId);
                });
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_t('conversation_deleted'))),
                );
              }
            },
            child:
                Text(_t('delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 48,
                  color: theme.colorScheme.primary.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _t('no_conversations_yet'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _t('no_conversations_subtitle'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PeopleScreen()));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  _t('start_messaging'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatTileWithProfile(Conversation chat, String userId) {
    final theme = Theme.of(context);
    final hasUnread = chat.unreadCount > 0;
    final otherId =
        chat.participantIds.firstWhere((id) => id != userId, orElse: () => '');
    return Consumer(
      builder: (context, ref, child) {
        final profileAsync = ref.watch(userProfileProvider(otherId));
        final profile = profileAsync.value;
        final fullName = profile?['username'] ?? 'User';
        final name = fullName.toString().split(' ').first;
        final profileImage = profile?['profile_image'];

        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          leading: Stack(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                backgroundImage: profileImage != null
                    ? CachedNetworkImageProvider(profileImage)
                    : null,
                child: profileImage == null
                    ? Text(
                        name.isNotEmpty
                            ? name.substring(0, 1).toUpperCase()
                            : 'U',
                        style: const TextStyle(fontWeight: FontWeight.bold))
                    : null,
              ),
            ],
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight:
                            hasUnread ? FontWeight.w900 : FontWeight.w700,
                        fontSize: 14)),
              ),
              Text(
                _formatTime(chat.lastMessageTimestamp),
                style: TextStyle(
                    fontSize: 10,
                    color: hasUnread ? const Color(0xFFFF008A) : Colors.grey),
              ),
              if (chat.isPinned)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child:
                      Icon(Icons.push_pin, size: 12, color: Color(0xFFFF008A)),
                ),
            ],
          ),
          subtitle: Text(
            _formatLastMessageSnippet(chat.lastMessage),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: hasUnread
              ? Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF008A),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    chat.unreadCount.toString(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold),
                  ),
                )
              : null,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  otherUserId: otherId,
                  otherUserName: name,
                  otherUserImage: profileImage,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildGroupTile(Map<String, dynamic> group) {
    final hasUnread = (group['unreadCount'] ?? 0) > 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        radius: 28,
        backgroundColor: const Color(0xFFFF008A).withValues(alpha: 0.1),
        backgroundImage: group['group_image'] != null
            ? CachedNetworkImageProvider(group['group_image'])
            : null,
        child: group['group_image'] == null
            ? const Icon(Icons.group_rounded, color: Color(0xFFFF008A))
            : null,
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(group['name'] ?? 'Group',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: hasUnread ? FontWeight.w900 : FontWeight.w700,
                    fontSize: 14)),
          ),
          Text(
            _formatTime(group['timestamp'] ?? group['created_at']),
            style: TextStyle(
                fontSize: 10,
                color: hasUnread ? const Color(0xFFFF008A) : Colors.grey),
          ),
          if (group['is_pinned'] == true)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Icon(Icons.push_pin, size: 12, color: Color(0xFFFF008A)),
            ),
        ],
      ),
      subtitle: Text(
        _formatLastMessageSnippet(group['lastMessage'] ?? group['description']),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GroupChatScreen(
              groupId: group['id'],
              groupName: group['name'],
              groupImage: group['group_image'],
            ),
          ),
        );
      },
    );
  }

  String _formatTime(dynamic timestamp) {
    if (timestamp == null) return '';
    try {
      final date =
          (timestamp is DateTime ? timestamp : DateTime.parse(timestamp))
              .toLocal();
      final now = DateTime.now();
      if (date.day == now.day &&
          date.month == now.month &&
          date.year == now.year) {
        return DateFormat.Hm().format(date);
      }
      return DateFormat('dd/MM/yy').format(date);
    } catch (_) {
      return '';
    }
  }

  String _formatLastMessageSnippet(String? text) {
    if (text == null || text.isEmpty) return '';
    final trimmed = text.trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final data = jsonDecode(trimmed);
        if (data is Map<String, dynamic>) {
          if (data.containsKey('name') || data.containsKey('title')) {
            final name = data['name'] ?? data['title'];
            if (name != null && name.toString().isNotEmpty) {
              return '📎 $name';
            }
          }
          final fallback = _t('shared_media').split(',').first;
          return '📎 $fallback';
        }
      } catch (_) {
        // Fallthrough if not valid JSON
      }
    }
    return trimmed;
  }

  Future<void> _respondToInvitation(String groupId, bool accept) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await ref
          .read(chatRepositoryProvider)
          .respondToInvitation(groupId, userId, accept);
      await _loadPendingInvitations(); // Reload counts
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(accept ? _t('joined_group') : _t('invitation_declined')),
            backgroundColor: accept ? Colors.green : Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _showPendingInvitations() async {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF008A).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.group_add_rounded,
                        color: Color(0xFFFF008A), size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('group_invitations'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'You have ${_pendingInvitations.length} pending requests',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                shrinkWrap: true,
                itemCount: _pendingInvitations.length,
                itemBuilder: (context, index) {
                  final invite = _pendingInvitations[index];
                  return Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.05),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF008A), Color(0xFFFF5CB8)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: invite['group_image'] != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.network(invite['group_image'],
                                    fit: BoxFit.cover),
                              )
                            : const Icon(Icons.group_rounded,
                                color: Colors.white, size: 28),
                      ),
                      title: Text(
                        invite['name'] ?? 'Group',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (invite['creator'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'by @${invite['creator']['username'] ?? 'unknown'}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              invite['description'] ?? 'Invited to join',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildActionButton(
                            icon: Icons.close_rounded,
                            color: Colors.redAccent,
                            onTap: () =>
                                _respondToInvitation(invite['id'], false),
                          ),
                          const SizedBox(width: 8),
                          _buildActionButton(
                            icon: Icons.check_rounded,
                            color: Colors.green,
                            onTap: () =>
                                _respondToInvitation(invite['id'], true),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}


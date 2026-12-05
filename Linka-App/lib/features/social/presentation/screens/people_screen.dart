import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'user_profile_view_screen.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../features/auth/data/auth_repository.dart';
import '../../data/story_provider.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/localization/app_translations.dart';

class PeopleScreen extends ConsumerStatefulWidget {
  final bool showBackButton;

  const PeopleScreen({super.key, this.showBackButton = true});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _filteredUsers = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      final res = await _supabase
          .from('profiles')
          .select()
          .or('role.eq.user,role.eq.seller,role.is.null')
          .order('followers_count', ascending: false)
          .order('created_at', ascending: false);

      List<Map<String, dynamic>> users = List<Map<String, dynamic>>.from(res);

      if (currentUserId != null) {
        // Get people I follow
        final iFollow = await _supabase
            .from('follows')
            .select('following_id')
            .eq('follower_id', currentUserId);

        // Get people who follow me
        final theyFollow = await _supabase
            .from('follows')
            .select('follower_id')
            .eq('following_id', currentUserId);

        final followingIds =
            (iFollow as List).map((f) => f['following_id'] as String).toSet();
        final followerIds =
            (theyFollow as List).map((f) => f['follower_id'] as String).toSet();

        for (var user in users) {
          user['is_following'] = followingIds.contains(user['id']);
          user['is_follower'] = followerIds.contains(user['id']);
          user['is_mutual'] = user['is_following'] && user['is_follower'];
        }
      }

      if (mounted) {
        setState(() {
          _users = users;
          _filteredUsers = _users;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFollow(Map<String, dynamic> user) async {
    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) return;

    final String userId = user['id'];
    final bool isCurrentlyFollowing = user['is_following'] ?? false;

    // Optimistic update
    setState(() {
      user['is_following'] = !isCurrentlyFollowing;
    });

    try {
      if (isCurrentlyFollowing) {
        await ref
            .read(authRepositoryProvider)
            .unfollowUser(currentUserId, userId);
        setState(() {
          user['is_mutual'] = false;
        });
      } else {
        await ref
            .read(authRepositoryProvider)
            .followUser(currentUserId, userId);

        if (user['is_follower'] == true) {
          user['is_mutual'] = true;
        }
      }

      // Refresh stories
      ref.read(storyProvider.notifier).fetchStories();
    } catch (e) {
      setState(() {
        user['is_following'] = isCurrentlyFollowing;
        user['is_mutual'] =
            isCurrentlyFollowing && (user['is_follower'] ?? false);
      });
    }
  }

  void _onSearch(String query) {
    if (query.isEmpty) {
      setState(() => _filteredUsers = _users);
      return;
    }
    final q = query.toLowerCase();
    setState(() {
      _filteredUsers = _users.where((u) {
        final username = (u['username'] ?? '').toString().toLowerCase();
        final fullName = (u['full_name'] ?? '').toString().toLowerCase();
        final phone = (u['phone'] ?? '').toString().toLowerCase();

        return username.contains(q) ||
            fullName.contains(q) ||
            phone.contains(q) ||
            (q.startsWith('@') && username.contains(q.substring(1))) ||
            username.contains(q.replaceAll('@', ''));
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(languageProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: widget.showBackButton,
        leading: widget.showBackButton ? const LinkaBackButton() : null,
        title: Text(
          t('explore_community'),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: LinkaBackground(
        child: Column(
          children: [
            // Minimal Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B).withValues(alpha: 0.4)
                      : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearch,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: t('search_names_tags'),
                    hintStyle: TextStyle(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
                    prefixIcon: Icon(Icons.search_rounded,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                        size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                  itemCount: _filteredUsers.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
                    indent: 68,
                  ),
                  itemBuilder: (context, index) {
                    final user = _filteredUsers[index];
                    return _buildUserListItem(user, theme, isDark);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserListItem(
      Map<String, dynamic> user, ThemeData theme, bool isDark) {
    final String? profileImage = user['profile_image'];
    final bool isVerified = user['is_verified'] ?? false;
    final String username = user['username'] ?? user['full_name'] ?? 'User';
    final String specialty = user['specialty'] ?? 'Community Member';

    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    final bool isFollowing = user['is_following'] == true;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          // Minimal Profile Photo
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => UserProfileViewScreen(userId: user['id']),
              ),
            ),
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                  backgroundImage:
                      profileImage != null && profileImage.isNotEmpty
                          ? CachedNetworkImageProvider(profileImage)
                          : null,
                  child: profileImage == null || profileImage.isEmpty
                      ? Icon(Icons.person_rounded,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                          size: 28)
                      : null,
                ),
                if (isVerified)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_rounded,
                          color: Color(0xFF00A3FF), size: 14),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Clean Info
          Expanded(
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => UserProfileViewScreen(userId: user['id']),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    username,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          specialty,
                          style: TextStyle(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (user['is_mutual'] == true) ...[
                        const SizedBox(width: 6),
                        _buildStatusBadge(t('friends').toUpperCase(),
                            const Color(0xFF10B981)),
                      ] else if (user['is_follower'] == true) ...[
                        const SizedBox(width: 6),
                        _buildStatusBadge(t('follows_you').toUpperCase(),
                            theme.colorScheme.primary),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Minimal Follow Button
          SizedBox(
            height: 32,
            child: ElevatedButton(
              onPressed: () => _toggleFollow(user),
              style: ElevatedButton.styleFrom(
                backgroundColor: isFollowing
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
                    : theme.colorScheme.primary,
                foregroundColor:
                    isFollowing ? theme.colorScheme.onSurface : Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: isFollowing
                      ? BorderSide(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.25))
                      : BorderSide.none,
                ),
              ),
              child: Text(
                isFollowing ? t('following') : t('follow'),
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 7,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}


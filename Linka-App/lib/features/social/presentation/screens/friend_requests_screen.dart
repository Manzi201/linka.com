import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'user_profile_view_screen.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../features/auth/data/auth_repository.dart';
import '../../data/story_provider.dart';
import '../../../../core/widgets/linka_back_button.dart';

class FriendRequestsScreen extends ConsumerStatefulWidget {
  const FriendRequestsScreen({super.key});

  @override
  ConsumerState<FriendRequestsScreen> createState() =>
      _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends ConsumerState<FriendRequestsScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _filteredUsers = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();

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
          .order('followers_count', ascending: false);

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

        // Filter to only show friend requests (followers who aren't mutuals)
        users = users
            .where((u) => u['is_follower'] == true && u['is_mutual'] != true)
            .toList();
      } else {
        users = [];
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
      } else {
        await ref
            .read(authRepositoryProvider)
            .followUser(currentUserId, userId);
      }

      // Refresh stories
      ref.read(storyProvider.notifier).fetchStories();
    } catch (e) {
      setState(() {
        user['is_following'] = isCurrentlyFollowing;
      });
    }
  }

  void _onSearch(String query) {
    setState(() {
      _filteredUsers = _users
          .where((u) =>
              (u['username'] ?? '')
                  .toLowerCase()
                  .contains(query.toLowerCase()) ||
              (u['full_name'] ?? '')
                  .toLowerCase()
                  .contains(query.toLowerCase()))
          .toList();
    });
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
        leading: const LinkaBackButton(),
        title: Text(
          'Friend Requests',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearch,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: 'Search requests...',
                    hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: Color(0xFF94A3B8)),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                ),
              ),
            ),
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_filteredUsers.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_add_disabled_rounded,
                        size: 80,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.1),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'No Friend Requests',
                        style: TextStyle(
                          color: theme.colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'When someone follows you, you\'ll see them here.',
                        style: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: _filteredUsers.length,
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
    final String username = user['username'] ?? 'User';
    final String fullName = user['full_name'] ?? 'Linka Member';

    // Notification-style colors from screenshot
    const purpleBg = Color(0xFF1E1B4B); // Deep indigo/purple
    const iconColor = Color(0xFF6366F1); // Bright purple

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large Notification-style Icon
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => UserProfileViewScreen(userId: user['id']),
              ),
            ),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: purpleBg,
                shape: BoxShape.circle,
                image: (profileImage != null && profileImage.isNotEmpty)
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(profileImage),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: (profileImage == null || profileImage.isEmpty)
                  ? const Icon(Icons.person_add_rounded,
                      color: iconColor, size: 24)
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          // Info Section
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
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isVerified) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.verified_rounded,
                            color: Color(0xFF00A3FF), size: 16),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '@$username started following you',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Recently',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Action Button
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: () => _toggleFollow(user),
                style: ElevatedButton.styleFrom(
                  backgroundColor: user['is_following'] == true
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
                      : theme.colorScheme.primary,
                  foregroundColor: user['is_following'] == true
                      ? theme.colorScheme.onSurface
                      : Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: user['is_following'] == true
                        ? BorderSide(color: theme.dividerColor.withValues(alpha: 0.5))
                        : BorderSide.none,
                  ),
                ),
                child: Text(
                  user['is_following'] == true ? 'Friends' : 'Follow Back',
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


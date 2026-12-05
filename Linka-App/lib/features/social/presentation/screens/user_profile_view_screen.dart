import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import '../../data/story_provider.dart';
import 'story_viewer_screen.dart';
import '../../../marketplace/domain/product.dart';
import '../../../marketplace/presentation/screens/product_details_screen.dart';

import '../../../../core/localization/app_translations.dart';
import '../../../../core/widgets/linka_back_button.dart';

class UserProfileViewScreen extends ConsumerStatefulWidget {
  final String userId;
  const UserProfileViewScreen({super.key, required this.userId});

  @override
  ConsumerState<UserProfileViewScreen> createState() =>
      _UserProfileViewScreenState();
}

class _UserProfileViewScreenState extends ConsumerState<UserProfileViewScreen>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _userProfile;
  List<Map<String, dynamic>> _userProducts = [];
  bool _isLoading = true;
  bool _isFollowing = false;
  bool _isFollower = false;
  bool _isMutualFollow = false;
  late TabController _tabController;
  List<Story> _userStories = [];

  static const _brandBlue = Color(0xFF0052D4);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchUserData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;

      // Use maybeSingle() to avoid exception when user not found
      final profileRes = await _supabase
          .from('profiles')
          .select()
          .eq('id', widget.userId)
          .maybeSingle();

      dynamic productsRes = [];
      try {
        productsRes = await _supabase
            .from('products')
            .select()
            .eq('seller_id', widget.userId)
            .order('created_at', ascending: false);
      } catch (e) {
        debugPrint('fetch products error: $e');
      }


      dynamic storiesRes = [];
      try {
        final twentyFourHoursAgo =
            DateTime.now().subtract(const Duration(hours: 24));
        storiesRes = await _supabase
            .from('stories')
            .select('*, profiles!user_id(username, profile_image)')
            .eq('user_id', widget.userId)
            .gte('created_at', twentyFourHoursAgo.toIso8601String());
      } catch (e) {
        debugPrint('fetch stories error: $e');
      }

      if (currentUserId != null && profileRes != null) {
        try {
          final followsRes = await _supabase.from('follows').select().or(
              'and(follower_id.eq.$currentUserId,following_id.eq.${widget.userId}),and(follower_id.eq.${widget.userId},following_id.eq.$currentUserId)');

          final List matches = followsRes as List;
          final bool iFollowThem =
              matches.any((f) => f['follower_id'] == currentUserId);
          final bool theyFollowMe =
              matches.any((f) => f['follower_id'] == widget.userId);

          if (mounted) {
            setState(() {
              _isFollowing = iFollowThem;
              _isFollower = theyFollowMe;
              _isMutualFollow = iFollowThem && theyFollowMe;
            });
          }
        } catch (e) {
          debugPrint('fetch follows error: $e');
        }
      }

      // Filter stories for mutual follow (or self)
      final bool canSeeStories =
          _isMutualFollow || currentUserId == widget.userId;
      if (!canSeeStories) {
        storiesRes = [];
      }

      if (mounted) {
        setState(() {
          _userProfile = profileRes; // null if not found
          _userProducts = List<Map<String, dynamic>>.from(productsRes);
          _userStories =
              (storiesRes as List).map((json) => Story.fromJson(json)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('fetchUserData error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFollow() async {
    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) return;

    final wasFollowing = _isFollowing;

    // Optimistic update
    setState(() {
      _isFollowing = !wasFollowing;
      _isMutualFollow = _isFollowing && _isFollower;
    });

    try {
      if (wasFollowing) {
        await _supabase.from('follows').delete().match({
          'follower_id': currentUserId,
          'following_id': widget.userId,
        });
      } else {
        await _supabase.from('follows').insert({
          'follower_id': currentUserId,
          'following_id': widget.userId,
        });
      }
      // Re-fetch data to sync with server and update counts
      await _fetchUserData();
    } catch (e) {
      debugPrint('Follow error: $e');
      // Rollback on error
      if (mounted) {
        setState(() {
          _isFollowing = wasFollowing;
          _isMutualFollow = _isFollowing && _isFollower;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_userProfile == null) {
      return Scaffold(
        appBar: AppBar(
          
          elevation: 0,
          leading: const LinkaBackButton(),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_off_rounded,
                  size: 64,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
              const SizedBox(height: 16),
              Text(
                t('user_not_found'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t('user_unavailable'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() => _isLoading = true);
                  _fetchUserData();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(t('try_again')),
              ),
            ],
          ),
        ),
      );
    }

    final profile = _userProfile!;
    final String username =
        profile['username'] ?? profile['full_name'] ?? 'User';
    final String? profileImage = profile['profile_image'];
    final bool isVerified = profile['is_verified'] ?? false;
    final bool isFeatured = profile['is_featured'] ?? false;
    final String specialization = profile['specialization'] ?? 'Linka Member';
    final int experience = profile['experience_years'] ?? 0;
    final String location = profile['location'] ?? 'Kigali, Rwanda';
    final int followersCount = profile['followers_count'] ?? 0;
    final int followingCount = profile['following_count'] ?? 0;
    final String handle = '@${username.toLowerCase().replaceAll(' ', '')}';

    String formatCount(int count) => count >= 1000
        ? '${(count / 1000).toStringAsFixed(1)}k'
        : count.toString();

    final primary = theme.colorScheme.primary;
    final isDark = theme.brightness == Brightness.dark;

    // Dynamic gradient derived from the user's chosen app color
    final headerGradient = LinearGradient(
      colors: [
        primary,
        Color.lerp(primary, Colors.white, 0.25) ?? primary,
        Color.lerp(primary, Colors.black, 0.1) ?? primary,
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 430,
            pinned: true,
            stretch: true,
            backgroundColor: primary,
            leadingWidth: 70,
            leading: const Padding(
              padding: EdgeInsets.only(left: 16),
              child: Center(
                child: LinkaBackButton(color: Colors.white),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      width: 40,
                      height: 40,
                      color: Colors.white.withValues(alpha: 0.25),
                      child: IconButton(
                        icon: const Icon(Icons.favorite_border,
                            color: Colors.white, size: 18),
                        onPressed: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(gradient: headerGradient),
                child: Stack(
                  children: [
                    // Decorative circles
                    Positioned(
                      right: -40,
                      top: -40,
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -30,
                      bottom: 80,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    // Profile Info
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 110, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Left: badges + info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isFeatured)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 5),
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.25),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.5)),
                                        ),
                                        child: const Text(
                                          'FEATURED',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.2),
                                        ),
                                      ),
                                    Text(
                                      username,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      handle,
                                      style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on,
                                            color: Colors.white, size: 14),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            location,
                                            style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.9),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Text('⭐',
                                            style: TextStyle(fontSize: 13)),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            '$specialization${experience > 0 ? ' | $experience+ Years of Experience' : ''}',
                                            style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.9),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Right: Avatar
                              Stack(
                                children: [
                                  GestureDetector(
                                    onTap: _userStories.isNotEmpty
                                        ? () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    StoryViewerScreen(
                                                        storyGroups: [
                                                      _userStories
                                                    ],
                                                        initialGroupIndex: 0),
                                              ),
                                            )
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.15),
                                            blurRadius: 16,
                                            offset: const Offset(0, 6),
                                          )
                                        ],
                                        border: _userStories.isNotEmpty
                                            ? Border.all(
                                                color: const Color(0xFFFF7A00),
                                                width: 3)
                                            : null,
                                      ),
                                      child: CircleAvatar(
                                        radius: 60,
                                        backgroundColor:
                                            primary.withValues(alpha: 0.4),
                                        backgroundImage: profileImage != null
                                            ? CachedNetworkImageProvider(
                                                profileImage)
                                            : null,
                                        child: profileImage == null
                                            ? const Icon(Icons.person,
                                                color: Colors.white, size: 60)
                                            : null,
                                      ),
                                    ),
                                  ),
                                  if (isVerified)
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white),
                                        child: const Icon(
                                            Icons.verified_rounded,
                                            color: Color(0xFF4FC3F7),
                                            size: 20),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          // Action Buttons
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ChatScreen(
                                          otherUserId: widget.userId,
                                          otherUserName: username),
                                    ),
                                  ),
                                  child: Container(
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.5)),
                                    ),
                                    child: Center(
                                      child: Text(t('message'),
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: _toggleFollow,
                                  child: Container(
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Center(
                                      child: Text(
                                        _isMutualFollow
                                            ? t('friends')
                                            : (_isFollowing
                                                ? t('following')
                                                : (_isFollower
                                                    ? t('follow_back')
                                                    : t('follow'))),
                                        style: TextStyle(
                                            color: primary,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Follower stats
                          Text(
                            '${formatCount(followersCount)} ${t('followers')}  •  ${t('following')} ${formatCount(followingCount)}',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF8FAFC),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(40)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, -6),
                  )
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 32),
                  // Stats
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatBlock(
                            '${_userProducts.length + _userStories.length}',
                            t('posts')),
                        _buildStatBlock('${profile['followers_count'] ?? 0}',
                            t('followers')),
                        _buildStatBlock('${profile['following_count'] ?? 0}',
                            t('following')),
                        _buildStatBlock('4.9', t('rating')),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Tab Bar Section
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: theme.brightness == Brightness.dark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 10,
                          )
                        ],
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        indicatorPadding: EdgeInsets.zero,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        indicator: BoxDecoration(
                          color: theme.brightness == Brightness.dark
                              ? const Color(0xFF334155)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        labelColor: theme.brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black,
                        unselectedLabelColor: Colors.grey,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 13),
                        unselectedLabelStyle: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                        tabs: [
                          Tab(text: t('marketplace')),
                          Tab(text: t('stories')),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Tab View Content
                  SizedBox(
                    height: 600,
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildGrid(_userProducts, t),
                        _buildStoriesGrid(t),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBlock(String count, String label) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(count,
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                letterSpacing: -0.5)),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
      ],
    );
  }

  Widget _buildGrid(List<Map<String, dynamic>> items, String Function(String) t) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_bag_outlined,
                size: 60,
                color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(t('no_content_available'),
                style: TextStyle(
                    color: Colors.grey[400], fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(24),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.8,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final String? imageUrl = (item['images'] as List?)?.first;

        return GestureDetector(
          onTap: () {
            final product = Product.fromJson(item);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProductDetailsScreen(product: product),
              ),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.03),
              border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.05)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CachedNetworkImage(
                    imageUrl: imageUrl ?? '',
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        Container(color: Colors.grey[100]),
                    errorWidget: (context, url, error) => Container(
                        color: Colors.grey[100],
                        child: const Icon(Icons.shopping_bag)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item['name'] ?? 'Product',
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              overflow: TextOverflow.ellipsis)),
                      Text('${(item['price'] ?? 0)} RWF',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color:
                                  Theme.of(context).colorScheme.primary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStoriesGrid(String Function(String) t) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final bool isOwnProfile = currentUserId == widget.userId;

    if (!isOwnProfile && !_isMutualFollow) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_person_rounded,
                size: 60,
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                _isFollowing
                    ? t('wait_follow_back_stories')
                    : t('follow_each_other_stories'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.grey[400],
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
              ),
            ),
          ],
        ),
      );
    }

    if (_userStories.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_rounded, size: 60, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(t('no_active_stories'),
                style: TextStyle(
                    color: Colors.grey[400], fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(24),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.7,
      ),
      itemCount: _userStories.length,
      itemBuilder: (context, index) {
        final story = _userStories[index];
        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => StoryViewerScreen(
                  storyGroups: [_userStories],
                  initialGroupIndex: 0,
                ),
              ),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: const Color(0xFFFF7A00).withValues(alpha: 0.3)),
            ),
            clipBehavior: Clip.antiAlias,
            child: CachedNetworkImage(
              imageUrl: story.url,
              fit: BoxFit.cover,
            ),
          ),
        );
      },
    );
  }
}


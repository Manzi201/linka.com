import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../marketplace/domain/product.dart';
import 'story_viewer_screen.dart';
import '../../data/story_provider.dart';
import '../../data/social_repository.dart';
import 'story_creation_screen.dart';
import 'package:dio/dio.dart';
import '../../../../core/services/universal_storage_service.dart';
import 'package:linka_app/core/navigation/navigation_provider.dart';
import 'notifications_screen.dart';
import '../../../../features/auth/data/auth_repository.dart';
import '../../../../core/localization/app_translations.dart';
import 'package:flutter/services.dart';
import 'people_screen.dart';
import 'promotions_screen.dart';
import 'user_profile_view_screen.dart';
import '../../../../features/marketplace/presentation/screens/product_details_screen.dart';
import '../../../../features/real_estate/domain/house.dart';
import '../../../../features/real_estate/presentation/screens/house_details_screen.dart';
import '../../../../shared/widgets/ad_promotion_widgets.dart';
import '../../../../shared/widgets/announcements_ticker.dart';

class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _trendingUsers = [];
  List<Product> _marketplaceItems = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredTrendingUsers = [];
  List<Product> _filteredMarketplaceItems = [];
  List<Map<String, dynamic>> _featuredHouses = [];
  String? _currentCity;

  List<Map<String, dynamic>> _ads = [];
  Map<String, Map<String, dynamic>> _sellerProfiles = {};

  late PageController _adsPageController;
  late PageController _featuredPageController;
  late PageController _marketplacePageController;
  late PageController _housesPageController;

  Timer? _adsTimer;
  Timer? _marketplaceTimer;
  Timer? _housesTimer;
  Timer? _featuredTimer;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _adsPageController = PageController(viewportFraction: 0.92);
    _featuredPageController = PageController(viewportFraction: 0.92);
    _marketplacePageController = PageController(viewportFraction: 0.92);
    _housesPageController = PageController(viewportFraction: 0.92);

    _fetchHomeData();
    _startAutoScroll();
    _startRefreshTimer();
  }

  void _startRefreshTimer() {
    // Refresh data every 30 minutes as requested
    _refreshTimer = Timer.periodic(const Duration(minutes: 30), (timer) {
      _fetchHomeData();
    });
  }

  void _startAutoScroll() {
    _startAdsAutoScroll();

    _marketplaceTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_marketplacePageController.hasClients || !mounted) return;
      if (ref.read(navigationProvider) != 0) return;
      if (_filteredMarketplaceItems.isEmpty) return;

      int nextPage = (_marketplacePageController.page?.toInt() ?? 0) + 1;
      if (nextPage >= _filteredMarketplaceItems.take(5).length) nextPage = 0;
      _marketplacePageController.animateToPage(nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOutQuart);
    });

    _housesTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_housesPageController.hasClients || !mounted) return;
      if (ref.read(navigationProvider) != 0) return;
      if (_featuredHouses.isEmpty) return;

      int nextPage = (_housesPageController.page?.toInt() ?? 0) + 1;
      if (nextPage >= _featuredHouses.length) nextPage = 0;
      _housesPageController.animateToPage(nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOutQuart);
    });

    _featuredTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (!_featuredPageController.hasClients || !mounted) return;
      if (ref.read(navigationProvider) != 0) return;
      if (_filteredTrendingUsers.isEmpty) return;

      int nextPage = (_featuredPageController.page?.toInt() ?? 0) + 1;
      if (nextPage >= _filteredTrendingUsers.take(8).length) nextPage = 0;
      _featuredPageController.animateToPage(nextPage,
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOutQuart);
    });
  }

  void _startAdsAutoScroll() {
    _adsTimer?.cancel();
    _adsTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_adsPageController.hasClients || !mounted) return;

      // Only scroll if we are on the Home tab (index 0)
      if (ref.read(navigationProvider) != 0) return;

      final currentPage = _adsPageController.page?.round() ?? 0;
      final totalAdsCount = _ads.length + 4; // Use consistent count
      if (totalAdsCount <= 1) return;

      // Check if current page is video
      bool isVideo = false;
      if (currentPage < _ads.length) {
        isVideo =
            _ads[currentPage]['type']?.toString().toLowerCase() == 'video';
      }

      // If it's a video, we do NOTHING. The AdMediaView's onLoopsCompleted handles the jump.
      if (isVideo) return;

      int nextPage = (currentPage + 1) % totalAdsCount;
      _adsPageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOutQuart,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _adsPageController.dispose();
    _featuredPageController.dispose();
    _marketplacePageController.dispose();
    _housesPageController.dispose();
    _adsTimer?.cancel();
    _marketplaceTimer?.cancel();
    _housesTimer?.cancel();
    _featuredTimer?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  Future<void> _fetchCurrentCity() async {
    if (_currentCity != null) return;
    try {
      final response = await Dio().get('http://ip-api.com/json/');
      if (response.statusCode == 200 && response.data['status'] == 'success') {
        _currentCity = response.data['city'];
        debugPrint('Detected city: $_currentCity');
      }
    } catch (e) {
      debugPrint('Error fetching city: $e');
    }
  }

  Future<void> _fetchHomeData() async {
    try {
      // Refresh stories
      ref.read(storyProvider.notifier).fetchStories();

      // Fetch city if not already known
      await _fetchCurrentCity();

      final currentUserId = _supabase.auth.currentUser?.id;

      // Update user's own location in profile if missing and city is detected
      if (currentUserId != null && _currentCity != null) {
        try {
          final profile = await _supabase
              .from('profiles')
              .select('location')
              .eq('id', currentUserId)
              .maybeSingle();
          if (profile != null &&
              (profile['location'] == null ||
                  profile['location'] == 'Unknown')) {
            await _supabase
                .from('profiles')
                .update({'location': _currentCity}).eq('id', currentUserId);
            debugPrint('Auto-updated user location to: $_currentCity');
          }
        } catch (e) {
          debugPrint('Error auto-updating profile location: $e');
        }
      }

      // ── Featured sellers: prioritized by location (proximity) ──
      List<Map<String, dynamic>> featuredRes = [];
      try {
        final res = await _supabase
            .from('profiles')
            .select(
                'id, username, profile_image, is_verified, is_featured, followers_count, following_count, specialization, location, role, created_at')
            .eq('role', 'seller')
            .limit(100); // Fetch more so we have plenty to sort

        featuredRes = (res as List)
            .map((u) => Map<String, dynamic>.from(u as Map))
            .toList();

        // 1. Filter current user
        if (currentUserId != null) {
          featuredRes =
              featuredRes.where((u) => u['id'] != currentUserId).toList();
        }

        // 2. Sort by Proximity (City match) first, then followers
        featuredRes.sort((a, b) {
          final aLocation = (a['location'] ?? '').toString().toLowerCase();
          final bLocation = (b['location'] ?? '').toString().toLowerCase();
          final cityLower = (_currentCity ?? '').toLowerCase();

          bool aMatches = cityLower.isNotEmpty && aLocation.contains(cityLower);
          bool bMatches = cityLower.isNotEmpty && bLocation.contains(cityLower);

          if (aMatches && !bMatches) return -1;
          if (!aMatches && bMatches) return 1;

          // If both match/don't match city, sort by followers
          return (b['followers_count'] ?? 0)
              .compareTo(a['followers_count'] ?? 0);
        });

        // 3. Take top 50
        featuredRes = featuredRes.take(50).toList();
      } catch (e) {
        debugPrint('Featured users fetch error: $e');
      }

      // ── Featured products ──
      List<dynamic> productRes = [];
      try {
        productRes = await _supabase
            .from('products')
            .select()
            .order('created_at', ascending: false)
            .limit(8);
      } catch (e) {
        debugPrint('Products fetch error: $e');
      }

      // Fetch seller profiles for products
      Map<String, Map<String, dynamic>> sellerProfilesMap = {};
      try {
        final sellerIds =
            productRes.map((p) => p['seller_id'] as String).toSet().toList();
        if (sellerIds.isNotEmpty) {
          final profiles = await _supabase
              .from('profiles')
              .select('id, username, profile_image')
              .inFilter('id', sellerIds);
          for (final p in profiles) {
            sellerProfilesMap[p['id'] as String] = Map<String, dynamic>.from(p);
          }
        }
      } catch (e) {
        debugPrint('Seller profiles fetch error: $e');
      }

      // ── Social posts ──
      // Removed from home feed

      // ── Ads ──
      List<Map<String, dynamic>> adsRes = [];
      try {
        final res = await _supabase
            .from('ads')
            .select('*, profiles!user_id(username, profile_image, role)')
            .eq('is_active', true)
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(10); // Increase limit to show more approved ads
        adsRes = List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('Ads fetch error: $e');
      }

      // ── Featured Real Estate ──
      List<Map<String, dynamic>> houseRes = [];
      try {
        final res = await _supabase
            .from('houses')
            .select()
            .order('created_at', ascending: false)
            .limit(5);
        houseRes = List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('Houses fetch error: $e');
      }


      debugPrint('Featured users loaded: ${featuredRes.length}');

      if (mounted) {
        // Fetch follow status for trending users
        Set<String> followingIds = {};
        Set<String> followerIds = {};

        if (currentUserId != null) {
          try {
            // People I follow
            final iFollow = await _supabase
                .from('follows')
                .select('following_id')
                .eq('follower_id', currentUserId);
            followingIds = (iFollow as List)
                .map((f) => f['following_id'] as String)
                .toSet();

            // People who follow me
            final theyFollow = await _supabase
                .from('follows')
                .select('follower_id')
                .eq('following_id', currentUserId);
            followerIds = (theyFollow as List)
                .map((f) => f['follower_id'] as String)
                .toSet();
          } catch (e) {
            debugPrint('Error fetching following status: $e');
          }
        }

        for (var user in featuredRes) {
          user['is_following'] = followingIds.contains(user['id']);
          user['is_follower'] = followerIds.contains(user['id']);
          user['is_mutual'] = user['is_following'] && user['is_follower'];
        }

        if (mounted) {
          setState(() {
            _ads = adsRes;
            _trendingUsers = featuredRes;
            _filteredTrendingUsers = _trendingUsers;

            _marketplaceItems =
                productRes.map((json) => Product.fromJson(json)).toList();
            _filteredMarketplaceItems = _marketplaceItems;

            _featuredHouses = houseRes;

            _sellerProfiles = sellerProfilesMap;

            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Home data fetch critical error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFollowUser(Map<String, dynamic> user) async {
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

      // Refresh stories because mutual status might have changed
      ref.read(storyProvider.notifier).fetchStories();
    } catch (e) {
      debugPrint('Error toggling follow: $e');
      // Revert on error
      setState(() {
        user['is_following'] = isCurrentlyFollowing;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(t('action_failed').replaceAll('{error}', e.toString()))),
        );
      }
    }
  }

  Future<void> _pickAndUploadStory() async {
    final picker = ImagePicker();
    final theme = Theme.of(context);
    try {
      final String? type = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: theme.scaffoldBackgroundColor,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(t('photo_story')),
                onTap: () => Navigator.pop(context, 'image'),
              ),
              ListTile(
                leading: const Icon(Icons.videocam_rounded),
                title: Text(t('video_story')),
                onTap: () => Navigator.pop(context, 'video'),
              ),
            ],
          ),
        ),
      );

      if (type == null) return;
      if (!mounted) return;

      final pickedStr = type == 'image'
          ? await picker.pickImage(source: ImageSource.gallery)
          : await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(seconds: 35),
            );

      if (pickedStr != null) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StoryCreationScreen(
              file: File(pickedStr.path),
              type: type,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error picking story: $e');
    }
  }

  void _handleSearch(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredMarketplaceItems = _marketplaceItems;
        _filteredTrendingUsers = _trendingUsers;
      } else {
        final searchLower = query.toLowerCase();

        _filteredMarketplaceItems = _marketplaceItems
            .where((item) =>
                item.name.toLowerCase().contains(searchLower) ||
                item.description.toLowerCase().contains(searchLower))
            .toList();

        _filteredTrendingUsers = _trendingUsers
            .where((user) =>
                (user['username'] ?? '')
                    .toString()
                    .toLowerCase()
                    .contains(searchLower) ||
                (user['full_name'] ?? '')
                    .toString()
                    .toLowerCase()
                    .contains(searchLower) ||
                (user['specialization'] ?? '')
                    .toString()
                    .toLowerCase()
                    .contains(searchLower))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final user = _supabase.auth.currentUser;
    final unreadNotificationsAsync = user != null
        ? ref.watch(unreadNotificationsCountProvider(user.id))
        : const AsyncValue<int>.data(0);
    final unreadNotifications = unreadNotificationsAsync.value ?? 0;

    String t(String key) =>
        AppTranslations.translate(ref.watch(languageProvider), key);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: theme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // Removed transparent bg to use theme color
        // No extendBodyBehindAppBar – AppBar stays fixed, doesn't float over content
        appBar: AppBar(
          
          elevation: 0,
          scrolledUnderElevation: 0,
          leadingWidth: 70,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(4),
                child: Image.asset(
                  'assets/logo/logo.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          title: RichText(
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
          centerTitle: false,
          actions: [
            IconButton(
              icon: const Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFFFACC15), size: 24),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const PromotionsScreen()));
              },
            ),
            IconButton(
              icon: Icon(Icons.people_outline_rounded,
                  color: theme.colorScheme.onSurface.withOpacity(0.7),
                  size: 24),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const PeopleScreen()));
              },
            ),
            IconButton(
              icon: Badge(
                label: Text(unreadNotifications.toString()),
                isLabelVisible: unreadNotifications > 0,
                backgroundColor: const Color(0xFFFF008A),
                child: Icon(Icons.notifications_none_outlined,
                    color: theme.colorScheme.onSurface, size: 24),
              ),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const NotificationsScreen()));
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _fetchHomeData,
                  color: theme.colorScheme.primary,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        _buildSearchBar(theme),

                        _buildSectionHeader(t('live_moments'), theme),
                        _buildStoriesSection(theme),
                        const SizedBox(height: 24),
                        _buildSectionHeader(t('promoted'), theme, onSeeAll: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const PromotionsScreen()));
                        }),
                        _buildAdsSection(theme),
                        const SizedBox(height: 32),
                        const SizedBox(height: 32),
                        _buildSectionHeader(t('featured_sellers'), theme,
                            onSeeAll: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const PeopleScreen()));
                        }),
                        _buildFeaturedUsersCarousel(theme),
                        const SizedBox(height: 32),
                        _buildSectionHeader(t('featured_products'), theme,
                            onSeeAll: () {
                          ref.read(navigationProvider.notifier).state = 1;
                        }),
                        _buildMarketplaceSection(theme),
                        const SizedBox(height: 32),
                        _buildSectionHeader(t('featured_real_estate'), theme,
                            onSeeAll: () {
                          ref.read(navigationProvider.notifier).state = 2;
                        }),
                        _buildHousesSection(theme),
                        const SizedBox(height: 32),

                        const AnnouncementsTicker(),
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
        ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: TextField(
        controller: _searchController,
        onChanged: _handleSearch,
        style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: t('search_placeholder_home'),
          hintStyle: TextStyle(
              color: theme.colorScheme.onSurface.withOpacity(0.4),
              fontSize: 15,
              fontWeight: FontWeight.w600),
          prefixIcon: Icon(Icons.search_rounded,
              color: theme.colorScheme.onSurface.withOpacity(0.4),
              size: 22),
          filled: true,
          fillColor: theme.colorScheme.onSurface.withOpacity(0.08),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide.none,
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
        ),
      ),
    );
  }


  Widget _buildSectionHeader(String title, ThemeData theme,
      {VoidCallback? onSeeAll}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (onSeeAll != null) const SizedBox(width: 8),
          if (onSeeAll != null)
            GestureDetector(
              onTap: onSeeAll,
              child: Text(
                t('see_all'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStoriesSection(ThemeData theme) {
    final stories = ref.watch(storyProvider);
    final isDark = theme.brightness == Brightness.dark;
    final currentUser = _supabase.auth.currentUser;

    // Find my stories
    final myStories =
        stories.where((s) => s.userId == currentUser?.id).toList();
    // Filter out my stories from the rest
    final otherStories =
        stories.where((s) => s.userId != currentUser?.id).toList();

    // Group other stories by user to avoid duplicates if someone posted multiple
    final Map<String, List<Story>> groupedStories = {};
    for (var s in otherStories) {
      if (!groupedStories.containsKey(s.userId)) {
        groupedStories[s.userId] = [];
      }
      groupedStories[s.userId]!.add(s);
    }
    final sortedUserIds = groupedStories.keys.toList();

    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: sortedUserIds.length + 1,
        itemBuilder: (context, index) {
          // ── My Story / Add Story card ──
          if (index == 0) {
            final String? profileImage =
                currentUser?.userMetadata?['profile_image'];
            final bool hasStory = myStories.isNotEmpty;
            return GestureDetector(
              onTap: hasStory
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => StoryViewerScreen(
                              storyGroups: [myStories], initialGroupIndex: 0)))
                  : _pickAndUploadStory,
              child: Container(
                width: 110,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Story preview or plain bg
                    if (hasStory && myStories.first.url.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: myStories.first.url,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const SizedBox(),
                      ),
                    // Gradient overlay
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.6),
                          ],
                          stops: const [0.4, 1.0],
                        ),
                      ),
                    ),
                    // Avatar + add button at top
                    Positioned(
                      top: 12,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: hasStory
                                        ? const Color(0xFF007AFF)
                                        : Colors.grey.withOpacity(0.3),
                                    width: 2.5),
                              ),
                              child: CircleAvatar(
                                radius: 26,
                                backgroundColor: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFE2E8F0),
                                backgroundImage: profileImage != null
                                    ? CachedNetworkImageProvider(profileImage)
                                    : null,
                                child: profileImage == null
                                    ? Icon(Icons.person,
                                        color: theme.colorScheme.primary,
                                        size: 24)
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: GestureDetector(
                                onTap: _pickAndUploadStory,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: theme.colorScheme.primary,
                                    border: Border.all(
                                        color: isDark
                                            ? const Color(0xFF1E293B)
                                            : Colors.white,
                                        width: 2),
                                  ),
                                  child: const Icon(Icons.add,
                                      color: Colors.white, size: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Label at bottom
                    Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Text(
                        hasStory ? 'My Story' : 'Add Story',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          shadows: [Shadow(blurRadius: 8, color: Colors.black)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // ── Other users' stories ──
          final userId = sortedUserIds[index - 1];
          final userStories = groupedStories[userId]!;
          final firstStory = userStories.first;
          final String name =
              firstStory.username ?? 'User ${userId.substring(0, 4)}';

          return GestureDetector(
            onTap: () {
              final allGroups =
                  sortedUserIds.map((id) => groupedStories[id]!).toList();
              // 'index' starts at 1 for other users, so index - 1 is their corresponding group index
              final groupIndex = index - 1;
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => StoryViewerScreen(
                          storyGroups: allGroups,
                          initialGroupIndex: groupIndex)));
            },
            child: Container(
              width: 110,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.black,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Story image fills the card
                  CachedNetworkImage(
                    imageUrl: firstStory.url,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFE2E8F0),
                      child: const Icon(Icons.person, color: Colors.grey),
                    ),
                  ),
                  // Gradient bottom overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.65),
                        ],
                        stops: const [0.45, 1.0],
                      ),
                    ),
                  ),
                  // Gradient ring avatar at top
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF007AFF),
                              Color(0xFFFF008A),
                              Color(0xFFFF7A00),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black, width: 2),
                          ),
                          child: CircleAvatar(
                            radius: 24,
                            backgroundImage:
                                CachedNetworkImageProvider(firstStory.url),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Username at bottom
                  Positioned(
                    bottom: 10,
                    left: 6,
                    right: 6,
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        shadows: [
                          Shadow(blurRadius: 10, color: Colors.black87)
                        ],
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

  Widget _buildAdsSection(ThemeData theme) {
    // Built-in promo cards that always show
    final List<Map<String, dynamic>> builtInPromos = [
      {
        'title': 'Scale Your Business\nin Rwanda with Linka',
        'subtitle': 'Reach thousands of buyers instantly.',
        'icon': Icons.rocket_launch_rounded,
        'gradient': [const Color(0xFF007AFF), const Color(0xFF4DA1FF)],
      },
      {
        'title': 'Safe & Secure Trading\nfor the Community',
        'subtitle': 'Encrypted chats and verified sellers.',
        'icon': Icons.shield_rounded,
        'gradient': [const Color(0xFF10B981), const Color(0xFF34D399)],
      },
      {
        'title': 'Find Your Dream Home\nin Rwanda',
        'subtitle': 'Browse premium real estate listings.',
        'icon': Icons.home_work_rounded,
        'gradient': [const Color(0xFFFF7A00), const Color(0xFFFFB347)],
      },
      {
        'title': 'Hire Top Experts\nfor Any Project',
        'subtitle': 'Connect with skilled professionals.',
        'icon': Icons.workspace_premium_rounded,
        'gradient': [const Color(0xFF6366F1), const Color(0xFF818CF8)],
      },
    ];

    // Combine real ads + built-in promos
    final int totalCount = _ads.length + builtInPromos.length;

    return SizedBox(
      height: 250,
      child: PageView.builder(
        controller: _adsPageController,
        itemCount: totalCount,
        itemBuilder: (context, index) {
          // Show real ads first, then built-in promos
          if (index < _ads.length) {
            return _buildRealAdCard(_ads[index], index);
          } else {
            return _buildBuiltInPromoCard(builtInPromos[index - _ads.length]);
          }
        },
      ),
    );
  }

  Widget _buildRealAdCard(Map<String, dynamic> ad, int index) {
    final profile = ad['profiles'];
    final isAdmin = (profile != null && profile['role'] == 'admin') || ad['user_id'] == null;
    
    final gradientColors = isAdmin 
      ? [const Color(0xFF1A1A1A), const Color(0xFF434343)] // Premium Dark for Admin
      : [
          [const Color(0xFFFF008A), const Color(0xFFFF5CB8)],
          [const Color(0xFF007AFF), const Color(0xFF4DA1FF)],
          [const Color(0xFFFF7A00), const Color(0xFFFFB347)],
        ][index % 3];

    final mediaUrls = ad['media_urls'] as List<dynamic>? ?? [];
    final String? mediaUrl =
        mediaUrls.isNotEmpty ? mediaUrls.first : ad['image_url'];

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdPromotionScreen(ad: ad),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background Media or Gradient
              if (mediaUrl != null)
                AdMediaView(
                  url: mediaUrl,
                  isMuted: false,
                  isVideo: ad['type']?.toString().toLowerCase() == 'video',
                  targetLoops: 1,
                  onLoopsCompleted: (count) {
                    if (count >= 1) {
                      final currentPage = _adsPageController.page?.round() ?? 0;
                      if (currentPage == index) {
                        if (_adsPageController.hasClients) {
                          int nextPage = (currentPage + 1) % (_ads.length + 4);
                          _adsPageController.animateToPage(nextPage,
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeInOutQuart);
                          _startAdsAutoScroll();
                        }
                      }
                    }
                  },
                )
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        gradientColors[0].withOpacity(0.8),
                        gradientColors[1].withOpacity(0.6),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              // Gradient Overlay for readability
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.1),
                      Colors.black.withOpacity(0.7),
                    ],
                  ),
                ),
              ),
              // Content
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isAdmin ? const Color(0xFFFFD700) : Colors.white24,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAdmin ? 'OFFICIAL' : 'PROMOTED',
                            style: TextStyle(
                              color: isAdmin ? Colors.black : Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.verified, color: Color(0xFFFFD700), size: 14),
                        ],
                      ],
                    ),
                    const Spacer(),
                    Text(
                      ad['title'] ?? 'Advertisement',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.white24,
                          backgroundImage: profile != null &&
                                  profile['profile_image'] != null
                              ? CachedNetworkImageProvider(
                                  profile['profile_image'])
                              : null,
                          child: profile == null ||
                                  profile['profile_image'] == null
                              ? const Icon(Icons.person,
                                  size: 12, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            profile != null
                                ? (profile['username'] ?? 'Advertiser')
                                : 'Linka Partner',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            color: Colors.white70, size: 12),
                      ],
                    ),
                  ],
                ),
              ),
              if (isAdmin)
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD700).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBuiltInPromoCard(Map<String, dynamic> promo) {
    final colors = promo['gradient'] as List<Color>;
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/promotions'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    colors[0].withOpacity(0.5),
                    colors[1].withOpacity(0.3),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PROMOTED',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        shadows: [
                          Shadow(
                            color: Colors.black,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Icon(promo['icon'] as IconData,
                        color: Colors.white.withOpacity(0.3), size: 40),
                    const SizedBox(height: 8),
                    Text(
                      promo['title'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18, // Reduced to prevent overflow
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      promo['subtitle'] as String,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedUsersCarousel(ThemeData theme) {
    if (_filteredTrendingUsers.isEmpty) {
      return Container(
        height: 280, // Same as other sections
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
            colors: [
              theme.colorScheme.onSurface.withOpacity(0.05),
              theme.colorScheme.onSurface.withOpacity(0.02),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
              color: theme.colorScheme.onSurface.withOpacity(0.05)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.people_outline_rounded,
                  color: theme.colorScheme.primary, size: 40),
            ),
            const SizedBox(height: 20),
            Text(
              t('no_featured_sellers'),
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Be the first to discover Linka trade stars',
              style: TextStyle(
                color: theme.colorScheme.onSurface.withOpacity(0.5),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const PeopleScreen()));
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(
                t('discover_people'),
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 280,
      child: PageView.builder(
        controller: _featuredPageController,
        itemCount: _filteredTrendingUsers.take(8).length,
        itemBuilder: (context, index) {
          final user = _filteredTrendingUsers[index];
          return _buildFeaturedSellerCard(user, theme);
        },
      ),
    );
  }

  Widget _buildFeaturedSellerCard(Map<String, dynamic> user, ThemeData theme) {
    final bool isVerified = user['is_verified'] ?? false;
    final String profileImage = user['profile_image'] ?? '';
    final String username = user['username'] ?? 'User';
    final String fullName = user['full_name'] ?? username;
    final String specialization = user['specialization'] ?? 'Top Seller';
    final String location = user['location'] ?? 'Linka Community';
    final int followers = user['followers_count'] ?? 0;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => UserProfileViewScreen(userId: user['id']),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
            colors: theme.brightness == Brightness.dark
                ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                : [Colors.white, const Color(0xFFF8FAFC)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: const [],
          border: Border.all(
              color: theme.colorScheme.onSurface.withOpacity(0.05)),
        ),
        child: Stack(
          children: [
            // Background Pattern or subtle icon
            Positioned(
              right: -20,
              top: -20,
              child: Icon(
                Icons.star_rounded,
                size: 120,
                color: theme.colorScheme.primary.withOpacity(0.03),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    children: [
                      Stack(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.primary,
                                width: 3,
                              ),
                              boxShadow: const [],
                            ),
                            child: ClipOval(
                              child: profileImage.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: profileImage,
                                      fit: BoxFit.cover,
                                      placeholder: (context, url) => Container(
                                        color: theme
                                            .colorScheme.surfaceContainerHighest,
                                        child: Icon(Icons.person,
                                            color: theme.colorScheme.primary,
                                            size: 40),
                                      ),
                                      errorWidget: (context, url, error) =>
                                          Container(
                                        color: theme.colorScheme.primary
                                            .withOpacity(0.1),
                                        child: Icon(Icons.person,
                                            color: theme.colorScheme.primary,
                                            size: 40),
                                      ),
                                    )
                                  : Container(
                                      color: theme.colorScheme.primary
                                          .withOpacity(0.1),
                                      child: Icon(Icons.person,
                                          color: theme.colorScheme.primary,
                                          size: 40),
                                    ),
                            ),
                          ),
                          if (isVerified)
                            Positioned(
                              bottom: 4,
                              right: 4,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.verified,
                                    color: Color(0xFF00A3FF), size: 20),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              '@$username',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.location_on_rounded,
                                    size: 12,
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.4)),
                                const SizedBox(width: 4),
                                Text(
                                  location,
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.5),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStat('Category', specialization, theme),
                        Container(
                            width: 1,
                            height: 24,
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.1)),
                        _buildStat('Followers', followers.toString(), theme),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _toggleFollowUser(user),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: user['is_following'] == true
                                ? theme.colorScheme.surfaceContainerHighest
                                : theme.colorScheme.primary,
                            foregroundColor: user['is_following'] == true
                                ? theme.colorScheme.onSurface
                                : Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          child: Text(
                            user['is_following'] == true
                                ? 'Following'
                                : 'Follow Store',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: IconButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => UserProfileViewScreen(
                                    userId: user['id']),
                              ),
                            );
                          },
                          icon: Icon(Icons.storefront_rounded,
                              color: theme.colorScheme.primary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value, ThemeData theme) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: theme.colorScheme.onSurface.withOpacity(0.5),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildMarketplaceSection(ThemeData theme) {
    if (_filteredMarketplaceItems.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 280,
      child: PageView.builder(
        controller: _marketplacePageController,
        itemCount: _filteredMarketplaceItems.take(5).length,
        itemBuilder: (context, index) {
          final product = _filteredMarketplaceItems[index];
          return _buildFeaturedProductCard(product, theme, index);
        },
      ),
    );
  }

  Widget _buildFeaturedProductCard(
      Product product, ThemeData theme, int index) {
    final sellerProfile = _sellerProfiles[product.sellerId];
    final String? sellerImage = sellerProfile?['profile_image'] as String?;
    final String sellerName =
        (sellerProfile?['username'] as String?) ?? 'Seller';
    final bool hasProductImage = product.images.isNotEmpty;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailsScreen(product: product),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          image: hasProductImage
              ? DecorationImage(
                  image: CachedNetworkImageProvider(product.images[0]),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.45),
                    BlendMode.darken,
                  ),
                )
              : null,
          gradient: !hasProductImage
              ? const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF334155)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          boxShadow: const [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'FEATURED PRODUCT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      shadows: [
                        Shadow(
                          color: Colors.black,
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  // Seller profile picture
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: sellerImage != null && sellerImage.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: sellerImage,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: Colors.grey[800],
                                child: const Icon(Icons.person,
                                    color: Colors.white54, size: 20),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: Colors.grey[800],
                                child: const Icon(Icons.person,
                                    color: Colors.white54, size: 20),
                              ),
                            )
                          : Container(
                              color: Colors.grey[800],
                              child: const Icon(Icons.person,
                                  color: Colors.white54, size: 20),
                            ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${product.price} RWF',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'by $sellerName',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded,
                      color: Colors.white70, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHousesSection(ThemeData theme) {
    if (_featuredHouses.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 280,
      child: PageView.builder(
        controller: _housesPageController,
        itemCount: _featuredHouses.length,
        itemBuilder: (context, index) {
          final houseJson = _featuredHouses[index];
          final house = House.fromJson(houseJson);
          return _buildFeaturedHouseCard(house, theme);
        },
      ),
    );
  }

  Widget _buildFeaturedHouseCard(House house, ThemeData theme) {
    final bool hasImage = house.images.isNotEmpty;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => HouseDetailsScreen(house: house),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          image: hasImage
              ? DecorationImage(
                  image: CachedNetworkImageProvider(house.images[0]),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.45),
                    BlendMode.darken,
                  ),
                )
              : null,
          gradient: !hasImage
              ? const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF334155)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          boxShadow: const [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'FEATURED PROPERTY',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      shadows: [
                        Shadow(
                          color: Colors.black,
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                house.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16, // Reduced from 20 to prevent overflow
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${house.price.toStringAsFixed(0)} RWF',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          house.location,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded,
                      color: Colors.white70, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreatePostSheet extends StatefulWidget {
  const _CreatePostSheet();

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final _contentController = TextEditingController();
  final _supabase = Supabase.instance.client;
  String _selectedMediaType = 'image';
  bool _isLive = false;
  bool _isLoading = false;

  Future<void> _handlePost() async {
    final text = _contentController.text.trim();
    if (text.isEmpty && _selectedMediaType == 'text') return;

    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      final canCreatePost = await _supabase.rpc('can_create_post');
      if (canCreatePost != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Only admins and sellers with at least one listing in their business category can post.',
              ),
            ),
          );
        }
        return;
      }

      String? mediaUrl;
      List<String> mediaUrls = [];

      if (_selectedMediaType != 'text') {
        final result = await FilePicker.platform.pickFiles(
          type: _selectedMediaType == 'image'
              ? FileType.image
              : (_selectedMediaType == 'video' ? FileType.video : FileType.any),
        );

        if (result != null && result.files.single.path != null) {
          final file = File(result.files.single.path!);
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_${result.files.single.name}';

          // Use UniversalStorageService (Cloudflare R2 + fallback) for all media
          mediaUrl = await UniversalStorageService.uploadFile(
            file: file,
            fileName: fileName,
            bucket: 'posts',
          );
          mediaUrls.add(mediaUrl);
        }
      }

      await _supabase.from('posts').insert({
        'user_id': user.id,
        'content': text,
        'media_type': _selectedMediaType,
        'is_live': _isLive,
        'media_urls': mediaUrls,
      });

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post published successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withOpacity(0.1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Text(
                  'Create Post',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withOpacity(0.8),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.primary.withOpacity(0.2),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handlePost,
                    style: ElevatedButton.styleFrom(
                      
                      foregroundColor: Colors.white,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Post',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor:
                          theme.colorScheme.primary.withOpacity(0.1),
                      child: const Icon(Icons.person),
                    ),
                    const SizedBox(width: 12),
                    const Text('Public',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const Icon(Icons.arrow_drop_down, size: 20),
                  ],
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _contentController,
                  maxLines: 8,
                  decoration: InputDecoration(
                    hintText: "What's on your mind?",
                    hintStyle: TextStyle(
                      fontSize: 18,
                      color: theme.colorScheme.onSurface.withOpacity(0.4),
                      fontWeight: FontWeight.w500,
                    ),
                    border: InputBorder.none,
                  ),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E293B).withOpacity(0.5)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                        color: theme.colorScheme.onSurface
                            .withOpacity(0.08)),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildMediaOption(
                        icon: Icons.image_rounded,
                        label: 'Photo',
                        color: const Color(0xFF007AFF),
                        isActive: _selectedMediaType == 'image',
                        onTap: () => setState(() {
                          _selectedMediaType = 'image';
                          _isLive = false;
                        }),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Divider(
                            height: 1,
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.05)),
                      ),
                      _buildMediaOption(
                        icon: Icons.videocam_rounded,
                        label: 'Video',
                        color: const Color(0xFF6366F1),
                        isActive: _selectedMediaType == 'video',
                        onTap: () => setState(() {
                          _selectedMediaType = 'video';
                          _isLive = false;
                        }),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Divider(
                            height: 1,
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.05)),
                      ),
                      _buildMediaOption(
                        icon: Icons.live_tv_rounded,
                        label: 'Live Stream',
                        color: const Color(0xFFF43F5E),
                        isActive: _isLive,
                        onTap: () => setState(() {
                          _selectedMediaType = 'live';
                          _isLive = true;
                        }),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Divider(
                            height: 1,
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.05)),
                      ),
                      _buildMediaOption(
                        icon: Icons.attach_file_rounded,
                        label: 'Document/File',
                        color: const Color(0xFF64748B),
                        isActive: _selectedMediaType == 'file',
                        onTap: () => setState(() {
                          _selectedMediaType = 'file';
                          _isLive = false;
                        }),
                      ),
                    ],
                  ),
                ),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaOption({
    required IconData icon,
    required String label,
    required Color color,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const Spacer(),
            if (isActive)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 12),
              ),
          ],
        ),
      ),
    );
  }
}


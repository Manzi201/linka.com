import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../data/auth_repository.dart';
import 'edit_profile_screen.dart';
import 'follows_list_screen.dart';

import '../../../marketplace/presentation/screens/add_product_screen.dart';
import '../../../marketplace/domain/product.dart';

import '../../../real_estate/presentation/screens/add_house_screen.dart';

import '../../../social/presentation/screens/post_video_screen.dart';
import '../../../social/presentation/screens/story_viewer_screen.dart';
import '../../../social/data/story_provider.dart';
import '../../../social/domain/video.dart';
import '../../../dashboard/presentation/screens/admin_dashboard_screen.dart';

import '../../../settings/presentation/screens/settings_screen.dart';

import '../../../dashboard/presentation/screens/seller_dashboard_screen.dart';
import '../../../dashboard/presentation/screens/seller_application_screen.dart';
import '../../../dashboard/presentation/screens/my_activity_screen.dart';

import '../../../../shared/widgets/linka_error_widget.dart';
import '../../../../core/navigation/navigation_provider.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../shared/widgets/typing_profile_name.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  // Removed AutomaticKeepAliveClientMixin to ensure profile refreshes on user change

  final _supabase = Supabase.instance.client;
  List<Video> _userVideos = [];
  List<Product> _userProducts = [];
  List<Story> _userStories = [];
  bool _hasPendingSellerApp = false;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  Future<void> _fetchUserData() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _userVideos = [];
          _userProducts = [];
          _userStories = [];
        });
      }
      return;
    }

    // Clear current data while loading new user data
    if (mounted) {
      setState(() {
        _userVideos = [];
        _userProducts = [];
        _userStories = [];
      });
    }

    try {
      final videosRes = await _supabase
          .from('videos')
          .select('*, profiles!user_id(username, profile_image)')
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      final productsRes = await _supabase
          .from('products')
          .select()
          .eq('seller_id', userId)
          .order('created_at', ascending: false);
      final storiesRes = await _supabase
          .from('stories')
          .select('*, profiles!user_id(username, profile_image)')
          .eq('user_id', userId)
          .gte(
              'created_at',
              DateTime.now()
                  .subtract(const Duration(hours: 24))
                  .toIso8601String());
      final sellerAppRes = await _supabase
          .from('seller_applications')
          .select()
          .eq('user_id', userId)
          .eq('status', 'pending')
          .maybeSingle();

      if (mounted) {
        setState(() {
          _userVideos =
              (videosRes as List).map((json) => Video.fromJson(json)).toList();
          _userProducts = (productsRes as List)
              .map((json) => Product.fromJson(json))
              .toList();
          _userStories =
              (storiesRes as List).map((json) => Story.fromJson(json)).toList();
          _hasPendingSellerApp = sellerAppRes != null;
        });
      }
    } catch (e) {
      // Handle error
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    // Listen for auth changes to clear state if user changes
    ref.listen<User?>(currentUserProvider, (previous, next) {
      if (previous?.id != next?.id) {
        _fetchUserData();
      }
    });

    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (user == null) {
      return Scaffold(
        
        body: Center(
            child: Text(t('not_logged_in'),
                style: TextStyle(
                    fontSize: 12, color: theme.colorScheme.onSurface))),
      );
    }

    final profileAsync = ref.watch(userProfileStreamProvider(user.id));

    return profileAsync.when(
      loading: () => const Scaffold(
        
          body: Center(child: CircularProgressIndicator())),
      error: (e, s) => Scaffold(
        
          body: LinkaErrorWidget(
            errorMessage: e.toString(),
            onRetry: () => ref.refresh(userProfileProvider(user.id)),
          )),
      data: (profile) {
        final profileData = profile ?? {};
        final String? profileImage =
            profileData['profile_image'] ?? user.userMetadata?['profile_image'];
        final String username =
            profileData['username'] ?? user.userMetadata?['username'] ?? 'User';
        final int followersCount = profileData['followers_count'] ?? 0;
        final int followingCount = profileData['following_count'] ?? 0;

        return Scaffold(
          
          appBar: AppBar(
            
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 70,
            title: LayoutBuilder(
              builder: (context, constraints) {
                final displayName = profileData['full_name'] ?? username;
                return ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: TypingProfileName(
                    name: displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      letterSpacing: -0.5,
                      color: Color(0xFFFF008A),
                    ),
                  ),
                );
              },
            ),
            centerTitle: false,
            leading: LinkaBackButton(
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  ref.read(navigationProvider.notifier).state = 0;
                }
              },
            ),
            actions: [
              IconButton(
                padding: EdgeInsets.zero,
                onPressed: () => _showCreateOptions(context, t),
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.add_box_outlined,
                      color: theme.colorScheme.onSurface, size: 20),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                padding: EdgeInsets.zero,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const SettingsScreen()),
                  );
                },
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.settings_outlined,
                      color: theme.colorScheme.onSurface, size: 20),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: RefreshIndicator(
              onRefresh: () async {
                final _ =
                    await ref.refresh(userProfileProvider(user.id).future);
                await _fetchUserData();
              },
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  // Premium Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xFFFF008A)
                                          .withValues(alpha: 0.2),
                                      const Color(0xFF007AFF)
                                          .withValues(alpha: 0.2),
                                    ],
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  if (_userStories.isNotEmpty) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => StoryViewerScreen(
                                          storyGroups: [_userStories],
                                          initialGroupIndex: 0,
                                        ),
                                      ),
                                    );
                                  } else if (profileImage != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => _FullScreenImage(
                                            imageUrl: profileImage,
                                            tag: 'my_avatar'),
                                      ),
                                    );
                                  }
                                },
                                child: Hero(
                                  tag: 'my_avatar',
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _userStories.isNotEmpty
                                            ? const Color(0xFFFF7A00)
                                            : Colors.transparent,
                                        width: 3,
                                      ),
                                    ),
                                    child: CircleAvatar(
                                      radius: 48,
                                      backgroundColor: isDark
                                          ? const Color(0xFF1E293B)
                                          : const Color(0xFFF3F4F6),
                                      backgroundImage: profileImage != null
                                          ? CachedNetworkImageProvider(
                                              profileImage)
                                          : null,
                                      child: profileImage == null
                                          ? Icon(Icons.person,
                                              size: 48,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.5))
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  profileData['full_name'] ?? username,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                      color: theme.colorScheme.onSurface,
                                      letterSpacing: -0.5),
                                ),
                                if (profileData['role'] == 'admin') ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF007AFF),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.verified_rounded, color: Colors.white, size: 10),
                                        SizedBox(width: 4),
                                        Text('OFFICIAL', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profileData['bio'] ?? t('vision_desc'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.7),
                                  fontWeight: FontWeight.w600,
                                  height: 1.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        // Stats Section
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.05)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildStatColumn(
                                  t('posts'),
                                  (_userVideos.length +
                                          _userProducts.length +
                                          _userStories.length)
                                      .toString(),
                                  theme),
                              _buildStatDivider(theme),
                              _buildStatColumn(t('followers'),
                                  followersCount.toString(), theme,
                                  onTap: () => _showFollowList(
                                      context, user.id, t('followers'), true)),
                              _buildStatDivider(theme),
                              _buildStatColumn(t('following'),
                                  followingCount.toString(), theme,
                                  onTap: () => _showFollowList(
                                      context, user.id, t('following'), false)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildEditShareButtons(context, theme, profileData),

                  const SizedBox(height: 12),
                  // Admin / Seller Sections
                  if (profileData['role'] == 'admin')
                    _buildManageLinkaSection(context, theme, t)
                  else if (profileData['role'] == 'seller')
                    _buildSellerDashboardSection(context, theme, t)
                  else if (_hasPendingSellerApp)
                    _buildPendingSellerSection(theme, t)
                  else
                    _buildBecomeSellerSection(context, theme, t),

                  if (profileData['role'] != 'admin') ...[
                    const SizedBox(height: 12),
                    _buildMyDashboardSection(context, theme, t),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSellerDashboardSection(
      BuildContext context, ThemeData theme, String Function(String) t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SellerDashboardScreen()),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0052D4), Color(0xFF4364F7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0052D4).withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.dashboard_customize_rounded,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('my_dashboard'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: -0.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('manage_business'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingSellerSection(
      ThemeData theme, String Function(String) t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.hourglass_empty_rounded,
                  color: Colors.orange, size: 26),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('app_sent'),
                    style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w900,
                        fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t('reviewing_request'),
                    style: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBecomeSellerSection(
      BuildContext context, ThemeData theme, String Function(String) t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SellerApplicationScreen()),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.verified_user_rounded,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('become_seller'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: -0.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('start_selling'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManageLinkaSection(
      BuildContext context, ThemeData theme, String Function(String) t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF000000), Color(0xFF1E293B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.admin_panel_settings_rounded,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Manage Linka Network',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: -0.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Admin Console & Controls',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMyDashboardSection(
      BuildContext context, ThemeData theme, String Function(String) t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MyActivityScreen()),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: theme.brightness == Brightness.dark
                ? const Color(0xFF1E293B)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.shopping_bag_outlined,
                    color: Color(0xFF10B981), size: 24),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('my_activity'),
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('orders_bookings_requests'),
                      style: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  size: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String count, ThemeData theme,
      {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(count,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: theme.colorScheme.onSurface)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatDivider(ThemeData theme) {
    return Container(
      width: 1,
      height: 25,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
    );
  }

  Widget _buildEditShareButtons(
      BuildContext context, ThemeData theme, Map<String, dynamic> profileData) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          EditProfileScreen(profile: profileData),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.05)),
                  ),
                  child: Center(
                    child: Text('Edit Profile',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Share.share('Check out my profile on Linka!'),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.1)),
                  ),
                  child: const Center(
                    child: Text('Share Profile',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10B981))),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateOptions(BuildContext context, String Function(String) t) {
    showModalBottomSheet(
      context: context,
      
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Wrap(
          children: [
            ListTile(
              leading:
                  const Icon(Icons.photo_rounded, color: Color(0xFFFF008A)),
              title: Text(t('photo')),
              subtitle: Text(t('share_life_moments')),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const PostVideoScreen()));
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.videocam_rounded, color: Color(0xFF007AFF)),
              title: Text(t('video')),
              subtitle: Text(t('share_immersive_videos')),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const PostVideoScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_bag_rounded,
                  color: Color(0xFFFF7A00)),
              title: Text(t('product')),
              subtitle: Text(t('list_items_market')),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AddProductScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.home_work, color: Color(0xFF6366F1)),
              title: Text(t('post_house'),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AddHouseScreen()));
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showFollowList(
      BuildContext context, String userId, String title, bool isFollowers) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowsListScreen(
          userId: userId,
          title: title,
          isFollowers: isFollowers,
        ),
      ),
    );
  }
}

class _FullScreenImage extends StatelessWidget {
  final String imageUrl;
  final String tag;
  const _FullScreenImage({required this.imageUrl, required this.tag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: Hero(
            tag: tag,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ),
      ),
    );
  }
}


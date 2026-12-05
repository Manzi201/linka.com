import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/house.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/house_repository.dart';
import 'package:linka_app/shared/widgets/full_screen_image_viewer.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'booking_screen.dart';

class HouseDetailsScreen extends ConsumerStatefulWidget {
  final House house;
  const HouseDetailsScreen({super.key, required this.house});

  @override
  ConsumerState<HouseDetailsScreen> createState() => _HouseDetailsScreenState();
}

class _HouseDetailsScreenState extends ConsumerState<HouseDetailsScreen> {
  final PageController _pageController = PageController();
  int _currentImageIndex = 0;
  bool _isLoadingOwner = true;
  Map<String, dynamic>? _ownerProfile;

  bool _isLiked = false;
  int _likesCount = 0;
  final String? _currentUserId = Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _fetchOwnerProfile();
    _fetchLikeStatus();
  }

  Future<void> _fetchLikeStatus() async {
    if (_currentUserId != null) {
      final isLiked = await ref
          .read(houseRepositoryProvider)
          .isHouseLiked(widget.house.id, _currentUserId!);
      if (mounted) setState(() => _isLiked = isLiked);
    }
    final count = await ref
        .read(houseRepositoryProvider)
        .getHouseLikesCount(widget.house.id);
    if (mounted) setState(() => _likesCount = count);
  }

  Future<void> _toggleLike() async {
    if (_currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to like properties')));
      return;
    }

    final newStatus = await ref
        .read(houseRepositoryProvider)
        .toggleHouseLike(widget.house.id, _currentUserId!);
    if (mounted) {
      setState(() {
        _isLiked = newStatus;
        if (newStatus) {
          _likesCount++;
        } else {
          _likesCount--;
        }
      });
    }
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref, String houseId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Property?'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(houseRepositoryProvider).deleteHouse(houseId);
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to listings
                ref.invalidate(housesListProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Property deleted')),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _fetchOwnerProfile() async {
    try {
      final response = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', widget.house.ownerId)
          .single();
      if (mounted) {
        setState(() {
          _ownerProfile = response;
          _isLoadingOwner = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingOwner = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final house = widget.house;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Container(
          margin: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 18, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        actions: [
          if (_currentUserId != null && _currentUserId == widget.house.ownerId)
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.white, size: 20),
                onPressed: () =>
                    _showDeleteDialog(context, ref, widget.house.id),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(
                _isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _isLiked ? const Color(0xFFFF008A) : Colors.white,
                size: 20,
              ),
              onPressed: _toggleLike,
            ),
          ),
        ],
      ),
      body: LinkaBackground(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 800;
            if (isWide) {
              return _buildWideLayout(context, house, theme, isDark);
            }
            return _buildMobileLayout(context, house, theme, isDark);
          },
        ),
      ),
      bottomNavigationBar: _buildBottomActionBar(context, house, theme, isDark),
    );
  }

  Widget _buildMobileLayout(
      BuildContext context, House house, ThemeData theme, bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildImageSection(house, theme, 400),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(house, theme),
                const SizedBox(height: 24),
                _buildAttributes(house, theme, isDark),
                const SizedBox(height: 24),
                _buildDescription(house, theme, isDark),
                const SizedBox(height: 24),
                _buildOwnerCard(theme, isDark, house),
                const SizedBox(height: 100), // Space for bottom bar
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideLayout(
      BuildContext context, House house, ThemeData theme, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 1,
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: _buildImageSection(house, theme, double.infinity,
                borderRadius: 32),
          ),
        ),
        Expanded(
          flex: 1,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                _buildHeader(house, theme),
                const SizedBox(height: 24),
                _buildAttributes(house, theme, isDark),
                const SizedBox(height: 32),
                _buildDescription(house, theme, isDark),
                const SizedBox(height: 32),
                _buildOwnerCard(theme, isDark, house),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImageSection(House house, ThemeData theme, double height,
      {double borderRadius = 0}) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: house.images.isNotEmpty
                ? PageView.builder(
                    controller: _pageController,
                    itemCount: house.images.length,
                    onPageChanged: (index) =>
                        setState(() => _currentImageIndex = index),
                    itemBuilder: (context, index) => GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullScreenImageViewer(
                            imageUrl: house.images[index],
                            title: house.title,
                          ),
                        ),
                      ),
                      child: Hero(
                        tag: house.images.isNotEmpty
                            ? house.images[index]
                            : 'house_${house.id}_$index',
                        child: CachedNetworkImage(
                          imageUrl: house.images[index],
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.05),
                            child: const Center(
                                child: CircularProgressIndicator()),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.05),
                            child: const Icon(Icons.error_outline),
                          ),
                        ),
                      ),
                    ),
                  )
                : Container(
                    color: Colors.grey[200],
                    child: const Icon(Icons.image_not_supported, size: 50)),
          ),
        ),
        if (house.images.length > 1)
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: house.images.asMap().entries.map((entry) {
                final isSelected = _currentImageIndex == entry.key;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: isSelected ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(House house, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      house.category.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    house.title,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.onSurface,
                      letterSpacing: -0.5,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'RWF ${house.price.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  house.isNegotiable ? 'Price is negotiable' : 'Fixed price',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(Icons.location_on_rounded,
                size: 16,
                color: theme.colorScheme.primary.withValues(alpha: 0.6)),
            const SizedBox(width: 4),
            Text(
              house.location,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            const Spacer(),
            Row(
              children: [
                const Icon(Icons.favorite_rounded,
                    color: Color(0xFFFF008A), size: 16),
                const SizedBox(width: 6),
                Text(
                  _likesCount > 0 ? '$_likesCount' : '0',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAttributes(House house, ThemeData theme, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildAttributeItem(Icons.king_bed_rounded, '${house.bedrooms ?? 0}',
            'Beds', theme, isDark),
        const SizedBox(width: 12),
        _buildAttributeItem(Icons.bathtub_rounded, '${house.bathrooms ?? 0}',
            'Baths', theme, isDark),
        const SizedBox(width: 12),
        _buildAttributeItem(Icons.square_foot_rounded,
            house.area?.toStringAsFixed(0) ?? "0", 'Sqft', theme, isDark),
      ],
    );
  }

  Widget _buildAttributeItem(
      IconData icon, String value, String label, ThemeData theme, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E293B).withValues(alpha: 0.5)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(height: 4),
            Text(value,
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
            Text(label,
                style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4))),
          ],
        ),
      ),
    );
  }

  Widget _buildDescription(House house, ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'About this property',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B).withValues(alpha: 0.5)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
          ),
          child: Text(
            house.description,
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerCard(ThemeData theme, bool isDark, House house) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Property Agent',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B).withValues(alpha: 0.5)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _ownerProfile?['profile_image'] != null
                      ? CachedNetworkImage(
                          imageUrl: _ownerProfile!['profile_image'],
                          fit: BoxFit.cover,
                        )
                      : const Icon(Icons.person, color: Colors.grey, size: 26),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _isLoadingOwner
                                ? 'Loading...'
                                : (_ownerProfile?['username'] ?? 'Agent'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 16),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (_ownerProfile?['is_verified'] == true)
                          const Icon(Icons.verified_rounded,
                              size: 14, color: Color(0xFF007AFF)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _ownerProfile?['created_at'] != null
                          ? 'Member since ${DateTime.parse(_ownerProfile!['created_at']).year}'
                          : 'Property Agent',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            color: Colors.amber, size: 12),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '5.0 (42 deals closed)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_ownerProfile?['phone'] != null)
                    Material(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          launchUrl(
                              Uri.parse('tel:${_ownerProfile!['phone']}'));
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Icon(Icons.phone_rounded,
                              size: 18, color: theme.colorScheme.primary),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Material(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        if (_isLoadingOwner) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              otherUserId: house.ownerId,
                              otherUserName:
                                  _ownerProfile?['username'] ?? 'Agent',
                            ),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Icon(Icons.message_rounded,
                            size: 18, color: theme.colorScheme.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActionBar(
      BuildContext context, House house, ThemeData theme, bool isDark) {
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.2)
            : Colors.white.withValues(alpha: 0.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(0),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            color: isDark
                ? Colors.black.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.4),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: 'Contact Agent',
                    icon: Icons.chat_bubble_rounded,
                    onTap: () {
                      if (_isLoadingOwner) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(
                            otherUserId: house.ownerId,
                            otherUserName:
                                _ownerProfile?['username'] ?? 'Agent',
                          ),
                        ),
                      );
                    },
                    isGradient: false,
                    theme: theme,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionButton(
                    label: _getHouseActionLabel(house.category),
                    icon: Icons.calendar_month_rounded,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => BookingScreen(house: house),
                        ),
                      );
                    },
                    isGradient: true,
                    theme: theme,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required bool isGradient,
    required ThemeData theme,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: isGradient
              ? const LinearGradient(
                  colors: [Color(0xFFFF7A00), Color(0xFFFF008A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: !isGradient
              ? theme.colorScheme.onSurface.withValues(alpha: 0.05)
              : null,
          boxShadow: isGradient
              ? [
                  BoxShadow(
                    color: const Color(0xFFFF008A).withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                color: isGradient ? Colors.white : theme.colorScheme.onSurface,
                size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color:
                      isGradient ? Colors.white : theme.colorScheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getHouseActionLabel(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('guest house')) return 'Booking';
    if (cat.contains('rent')) return 'Rent Now';
    if (cat.contains('sale')) return 'Buy Now';
    return 'Book Viewing';
  }
}


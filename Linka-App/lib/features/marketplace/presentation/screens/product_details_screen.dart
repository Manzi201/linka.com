import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/product.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cart_screen.dart';
import 'package:linka_app/shared/widgets/full_screen_image_viewer.dart';
import '../../data/marketplace_repository.dart';
import 'order_screen.dart';
import '../../data/cart_provider.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  final Product product;
  const ProductDetailsScreen({super.key, required this.product});

  @override
  ConsumerState<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  int _currentImageIndex = 0;
  int _quantity = 1;
  final PageController _pageController = PageController();
  Map<String, dynamic>? _sellerProfile;
  bool _isLoadingSeller = true;
  bool _isLiked = false;
  int _likesCount = 0;
  final String? _currentUserId = Supabase.instance.client.auth.currentUser?.id;
  String? _selectedSize;
  String? _selectedDeliveryMethod;

  @override
  void initState() {
    super.initState();
    unawaited(_recordProductView());
    _fetchOtherUserProfile();
    _fetchLikeStatus();
    if (widget.product.availableSizes.isNotEmpty) {
      _selectedSize = widget.product.availableSizes.first;
    }
    if (widget.product.deliveryOptions.isNotEmpty) {
      _selectedDeliveryMethod = widget.product.deliveryOptions.first;
    }
  }

  Future<void> _recordProductView() async {
    try {
      await ref
          .read(marketplaceRepositoryProvider)
          .incrementProductView(widget.product.id);
    } catch (error) {
      debugPrint('Failed to increment product views: $error');
    }
  }

  Future<void> _fetchLikeStatus() async {
    if (_currentUserId != null) {
      final isLiked = await ref
          .read(marketplaceRepositoryProvider)
          .isProductLiked(widget.product.id, _currentUserId!);
      if (mounted) setState(() => _isLiked = isLiked);
    }
    final count = await ref
        .read(marketplaceRepositoryProvider)
        .getProductLikesCount(widget.product.id);
    if (mounted) setState(() => _likesCount = count);
  }

  Future<void> _toggleLike() async {
    if (_currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to like products')));
      return;
    }

    final newStatus = await ref
        .read(marketplaceRepositoryProvider)
        .toggleProductLike(widget.product.id, _currentUserId!);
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

  Future<void> _fetchOtherUserProfile() async {
    try {
      final res = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', widget.product.sellerId)
          .single();
      if (mounted) {
        setState(() {
          _sellerProfile = res;
          _isLoadingSeller = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingSeller = false);
    }
  }

  void _showDeleteDialog(
      BuildContext context, WidgetRef ref, String productId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product?'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(marketplaceRepositoryProvider)
                  .deleteProduct(productId);
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to listings
                ref.invalidate(productsListProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Product deleted')),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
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
            color: Colors.black.withOpacity(0.3),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 18, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        actions: [
          if (_currentUserId != null &&
              _currentUserId == widget.product.sellerId)
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.3),
                shape: BoxShape.circle,
              ),
              child: Consumer(
                builder: (context, ref, _) {
                  return IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.white, size: 20),
                    onPressed: () =>
                        _showDeleteDialog(context, ref, widget.product.id),
                  );
                },
              ),
            ),
          Consumer(
            builder: (context, ref, _) {
              final cartCount = ref.watch(cartProvider).length;
              return Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.shopping_bag_outlined,
                          color: Colors.white, size: 20),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const CartScreen())),
                    ),
                    if (cartCount > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF008A),
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 14,
                            minHeight: 14,
                          ),
                          child: Text(
                            '$cartCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 7,
                              fontWeight: FontWeight.w900,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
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
              return _buildWideLayout(context, product, theme, isDark);
            }
            return _buildMobileLayout(context, product, theme, isDark);
          },
        ),
      ),
      bottomNavigationBar:
          _buildBottomActionBar(context, product, theme, isDark),
    );
  }

  Widget _buildMobileLayout(
      BuildContext context, Product product, ThemeData theme, bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildImageSection(product, theme, 400),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(product, theme),
                const SizedBox(height: 24),
                _buildQuantitySelector(theme, isDark),
                const SizedBox(height: 24),
                if (widget.product.availableSizes.isNotEmpty) ...[
                  _buildSizeSelector(theme, isDark),
                  const SizedBox(height: 24),
                ],
                if (widget.product.deliveryOptions.isNotEmpty) ...[
                  _buildDeliverySelector(theme, isDark),
                  const SizedBox(height: 24),
                ],
                _buildDescription(product, theme, isDark),
                const SizedBox(height: 24),
                _buildSellerCard(theme, isDark),
                const SizedBox(height: 100), // Space for bottom bar
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideLayout(
      BuildContext context, Product product, ThemeData theme, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 1,
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: _buildImageSection(product, theme, double.infinity,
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
                _buildHeader(product, theme),
                const SizedBox(height: 32),
                if (widget.product.availableSizes.isNotEmpty) ...[
                  _buildSizeSelector(theme, isDark),
                  const SizedBox(height: 32),
                ],
                if (widget.product.deliveryOptions.isNotEmpty) ...[
                  _buildDeliverySelector(theme, isDark),
                  const SizedBox(height: 32),
                ],
                _buildDescription(product, theme, isDark),
                const SizedBox(height: 32),
                _buildSellerCard(theme, isDark),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImageSection(Product product, ThemeData theme, double height,
      {double borderRadius = 0}) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: product.images.isNotEmpty
                ? PageView.builder(
                    controller: _pageController,
                    itemCount: product.images.length,
                    onPageChanged: (index) =>
                        setState(() => _currentImageIndex = index),
                    itemBuilder: (context, index) => GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullScreenImageViewer(
                            imageUrl: product.images[index],
                            title: product.name,
                          ),
                        ),
                      ),
                      child: Hero(
                        tag: product.images[index],
                        child: CachedNetworkImage(
                          imageUrl: product.images[index],
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.05),
                            child: const Center(
                                child: CircularProgressIndicator()),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: theme.colorScheme.onSurface
                                .withOpacity(0.05),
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
        if (product.images.length > 1)
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: product.images.asMap().entries.map((entry) {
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
                        : Colors.white.withOpacity(0.5),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        Positioned(
          top: 75,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.favorite_rounded,
                    color: Color(0xFFFF008A), size: 12),
                const SizedBox(width: 4),
                Text(
                  '$_likesCount',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(Product product, ThemeData theme) {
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
                      color: theme.colorScheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      product.category.toUpperCase(),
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
                    product.name,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.onSurface,
                      letterSpacing: -1,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'RWF ${product.price.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                    letterSpacing: -0.5,
                  ),
                ),
                if (product.oldPrice != null)
                  Text(
                    'RWF ${product.oldPrice!.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.lineThrough,
                      color: theme.colorScheme.onSurface.withOpacity(0.4),
                    ),
                  ),
                Text(
                  product.isNegotiable
                      ? 'Price is negotiable'
                      : 'Price is fixed',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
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
                color: theme.colorScheme.primary.withOpacity(0.6)),
            const SizedBox(width: 4),
            Text(
              product.location ?? 'Kigali, Rwanda',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
            const Spacer(),
            Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    _isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isLiked
                        ? const Color(0xFFFF008A)
                        : theme.colorScheme.onSurface.withOpacity(0.6),
                    size: 18,
                  ),
                  onPressed: _toggleLike,
                ),
                const SizedBox(width: 6),
                Text(
                  '$_likesCount',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDescription(Product product, ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'About this item',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                letterSpacing: -0.5,
              ),
            ),
            const Spacer(),
            Icon(Icons.info_outline_rounded,
                size: 18,
                color: theme.colorScheme.onSurface.withOpacity(0.3)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B).withOpacity(0.5)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: theme.colorScheme.onSurface.withOpacity(0.05)),
          ),
          child: Text(
            product.description,
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSellerCard(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seller Profile',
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
                ? const Color(0xFF1E293B).withOpacity(0.5)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: theme.colorScheme.onSurface.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: theme.colorScheme.primary.withOpacity(0.1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _sellerProfile?['profile_image'] != null
                      ? CachedNetworkImage(
                          imageUrl: _sellerProfile!['profile_image'],
                          fit: BoxFit.cover,
                        )
                      : const Icon(Icons.person, color: Colors.grey, size: 30),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _isLoadingSeller
                              ? 'Loading...'
                              : (_sellerProfile?['username'] ?? 'Seller'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 16),
                        ),
                        const SizedBox(width: 6),
                        if (_sellerProfile?['is_verified'] == true)
                          const Icon(Icons.verified_rounded,
                              size: 16, color: Color(0xFF007AFF)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isLoadingSeller
                          ? 'Loading...'
                          : 'Member since ${DateTime.tryParse(_sellerProfile?['created_at'] ?? '')?.year ?? 2024}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            theme.colorScheme.onSurface.withOpacity(0.4),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            color: Colors.amber, size: 14),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '4.9 (230 reviews)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurface
                                  .withOpacity(0.6),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (widget.product.sellerPhone != null &&
                        widget.product.sellerPhone!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      // Phone call button
                      GestureDetector(
                        onTap: () async {
                          final Uri telLaunchUri = Uri(
                            scheme: 'tel',
                            path: widget.product.sellerPhone,
                          );
                          if (await canLaunchUrl(telLaunchUri)) {
                            await launchUrl(telLaunchUri);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.green.withOpacity(0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.phone_rounded,
                                  size: 12, color: Colors.green),
                              const SizedBox(width: 6),
                              Text(
                                widget.product.sellerPhone!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // WhatsApp button using same number
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: _orderViaWhatsApp,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: const Color(0xFF25D366).withOpacity(0.3)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chat_rounded,
                                  size: 12, color: Color(0xFF25D366)),
                              SizedBox(width: 6),
                              Text(
                                'WhatsApp Order',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF25D366),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else if ((_sellerProfile?['phone'] as String?)?.isNotEmpty == true) ...[
                      // Fallback: use profile phone when product has no seller_phone
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _orderViaWhatsApp,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: const Color(0xFF25D366).withOpacity(0.3)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chat_rounded,
                                  size: 12, color: Color(0xFF25D366)),
                              SizedBox(width: 6),
                              Text(
                                'Ota Order kuri WhatsApp',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF25D366),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton.filledTonal(
                    onPressed: () {},
                    icon: const Icon(Icons.person_add_rounded, size: 20),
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
      BuildContext context, Product product, ThemeData theme, bool isDark) {
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withOpacity(0.2)
            : Colors.white.withOpacity(0.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(0),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            color: isDark
                ? Colors.black.withOpacity(0.4)
                : Colors.white.withOpacity(0.4),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: 'WhatsApp',
                    icon: Icons.chat_rounded,
                    onTap: () => _orderViaWhatsApp(),
                    isGradient: false,
                    theme: theme,
                    color: const Color(0xFF25D366), // WhatsApp green
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionButton(
                    label: product.stockQuantity != null && product.stockQuantity == 0 ? 'Out of Stock' : 'Order Now',
                    icon: product.stockQuantity != null && product.stockQuantity == 0 ? Icons.remove_shopping_cart_rounded : Icons.shopping_cart_checkout_rounded,
                    onTap: product.stockQuantity != null && product.stockQuantity == 0 ? () {} : () => _showPaymentDialog(context),
                    isGradient: product.stockQuantity == null || product.stockQuantity! > 0,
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
    Color? color, // optional override color for non-gradient buttons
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
              ? (color ?? theme.colorScheme.onSurface.withOpacity(0.10))
              : null,
          boxShadow: isGradient
              ? [
                  BoxShadow(
                    color: const Color(0xFFFF008A).withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : color != null
                  ? [
                      BoxShadow(
                        color: color.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                color: (isGradient || color != null)
                    ? Colors.white
                    : theme.colorScheme.onSurface,
                size: 20),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: (isGradient || color != null)
                    ? Colors.white
                    : theme.colorScheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuantitySelector(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quantity',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B).withOpacity(0.5)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: theme.colorScheme.onSurface.withOpacity(0.05)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildQtyBtn(
                icon: Icons.remove_rounded,
                onTap: () {
                  if (_quantity > 1) setState(() => _quantity--);
                },
                theme: theme,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '$_quantity',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _buildQtyBtn(
                icon: Icons.add_rounded,
                onTap: () {
                  if (widget.product.stockQuantity == null || _quantity < widget.product.stockQuantity!) {
                    setState(() => _quantity++);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Only ${widget.product.stockQuantity} items in stock'))
                    );
                  }
                },
                theme: theme,
              ),
              if (widget.product.stockQuantity != null) ...[
                const SizedBox(width: 16),
                Text(
                  '${widget.product.stockQuantity} available',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: widget.product.stockQuantity == 0 ? Colors.red : theme.colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQtyBtn({
    required IconData icon,
    required VoidCallback onTap,
    required ThemeData theme,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: theme.colorScheme.primary),
      ),
    );
  }

  Widget _buildSizeSelector(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Size',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          children: widget.product.availableSizes.map((size) {
            final isSelected = _selectedSize == size;
            return GestureDetector(
              onTap: () => setState(() => _selectedSize = size),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : (isDark ? const Color(0xFF1E293B) : Colors.white),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withOpacity(0.1),
                    width: 1.5,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: theme.colorScheme.primary.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  size,
                  style: TextStyle(
                    color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDeliverySelector(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Delivery Method',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: widget.product.deliveryOptions.map((option) {
            final isSelected = _selectedDeliveryMethod == option;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedDeliveryMethod = option),
                child: Container(
                  margin: const EdgeInsets.all(4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primary
                        : (isDark ? const Color(0xFF1E293B) : Colors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface.withOpacity(0.1),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        option == 'Delivery' ? Icons.local_shipping_rounded : Icons.store_rounded,
                        size: 16,
                        color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        option,
                        style: TextStyle(
                          color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  String _whatsappImageUrl(String imageUrl) {
    const storagePrefix =
        'https://xspvldealkcmxxmsomil.supabase.co/storage/v1/object/public/ads/products/';
    if (!imageUrl.startsWith(storagePrefix)) return imageUrl;
    return 'https://linkamarket.store/product/image/${imageUrl.substring(storagePrefix.length)}';
  }

  /// Opens WhatsApp with a pre-filled order message to the seller's phone number.
  /// Priority: seller's profile phone → product's seller_phone field.
  Future<void> _orderViaWhatsApp() async {
    // Use profile phone first (most reliable), fallback to product seller_phone
    final sellerPhone = (_sellerProfile?['phone'] as String?)?.trim().isNotEmpty == true
        ? _sellerProfile!['phone'] as String
        : widget.product.sellerPhone?.trim() ?? '';

    if (sellerPhone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Umuguzi ntabwo yashyize nimero ya WhatsApp. Gerageza ubutumwa bwa app.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // Build pre-filled order message
    final product = widget.product;
    final totalPrice = product.price * _quantity;

    final String selectedImageUrl = product.images.isNotEmpty
        ? product.images[_currentImageIndex]
        : '';
    final String whatsappImage = _whatsappImageUrl(selectedImageUrl);

    final StringBuffer msg = StringBuffer();
    msg.writeln('👋 Muraho! Ndashaka guta order kuri Linka App:');
    msg.writeln('');
    msg.writeln('🛍️ *Igicuruzwa:* ${product.name}');
    msg.writeln('💰 *Igiciro:* ${totalPrice.toStringAsFixed(0)} RWF');
    msg.writeln('📦 *Umubare:* $_quantity');
    if (_selectedSize != null) {
      msg.writeln('📐 *Ingano:* $_selectedSize');
    }
    if (_selectedDeliveryMethod != null) {
      msg.writeln('🚚 *Kohereza:* $_selectedDeliveryMethod');
    }
    if (product.location != null && product.location!.isNotEmpty) {
      msg.writeln('📍 *Aho iherereye:* ${product.location}');
    }
    if (whatsappImage.isNotEmpty) {
      msg.writeln('');
      msg.writeln('🖼️ Ifoto: $whatsappImage');
    }
    msg.writeln('');
    msg.writeln('Murakoze! 🙏');

    // Normalize phone: 07x → 2507x, strip non-digits
    String rawPhone = sellerPhone.replaceAll(RegExp(r'\D'), '');
    if (rawPhone.startsWith('0')) {
      rawPhone = '250${rawPhone.substring(1)}';
    } else if (!rawPhone.startsWith('250') && rawPhone.isNotEmpty) {
      rawPhone = '250$rawPhone';
    }

    // wa.me deep link — opens WhatsApp directly with pre-filled message
    final Uri whatsappUri = Uri.parse(
      'https://wa.me/$rawPhone?text=${Uri.encodeComponent(msg.toString())}',
    );

    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp ntiyashobotse. Reba ko uyifite kwinstalowa.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showPaymentDialog(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderScreen(
          product: widget.product,
          quantity: _quantity,
          selectedImage: widget.product.images.isNotEmpty
              ? widget.product.images[_currentImageIndex]
              : null,
          selectedSize: _selectedSize,
          deliveryChoice: _selectedDeliveryMethod,
        ),
      ),
    );
  }
}

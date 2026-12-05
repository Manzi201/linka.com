import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/marketplace_repository.dart';
import '../../domain/product.dart';
import '../../data/cart_provider.dart';
import 'add_product_screen.dart';
import 'product_details_screen.dart';
import '../../../auth/data/auth_repository.dart';
import 'cart_screen.dart';
import '../../../../core/widgets/linka_back_button.dart';

class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // Subcategory definitions — must match add_product_screen & repository logic
  static const Map<String, List<String>> _subcategoryMap = {
    'Electronics': [
      'Smartphones and accessories',
      'Video games and consoles',
      'Computers and tablets',
      'Cameras and photos',
      'Camera drones',
      'Refurbished',
      'Smart home',
      'Apple',
      'Samsung',
      'Portable audio and headphones',
      'Smart watches',
      'Deals',
    ],
    'Fashion': [
      'Footwear',
      'Women\'s clothing',
      'Footwear for women',
      'Men\'s clothing',
      'Men\'s footwear',
      'Watches',
      'Jewelry',
      'Accessories for men',
      'Accessories for women',
      'Bags and wallets for women',
      'Mens sunglasses',
      'Womens sunglasses',
      'Sneakers',
      'Deals',
    ],
    'Beauty': [
      'Beauty',
      'Makeup',
      'Health',
      'K-Beauty',
      'Manicure and pedicure',
      'Hair products',
      'Skin products',
      'Orthopedic products',
      'Vitamins and food supplements',
      'Shaving and waxing',
      'Bath and personal hygiene',
      'Oral hygiene',
      'Massagers',
      'Deals',
    ],
    'Vehicles': [
      'Cars',
      'Motorcycles',
      'Trucks',
      'Spare parts',
      'Boats',
    ],
    'Home': [
      'Kitchen appliances',
      'Bedroom',
      'Living room',
      'Garden',
      'Tools',
    ],
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final productsAsync = ref.watch(productsListProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 70,
          leading: const LinkaBackButton(),
          title: Text(
            'Market',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              letterSpacing: -0.5,
            ),
          ),
          centerTitle: true,
          actions: [
            Consumer(
              builder: (context, ref, child) {
                final cartCount = ref.watch(cartProvider).length;
                return Stack(
                  children: [
                    IconButton(
                      icon: Icon(Icons.shopping_bag_outlined,
                          color: theme.colorScheme.onSurface, size: 24),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const CartScreen())),
                    ),
                    if (cartCount > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF008A),
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$cartCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddProductScreen())),
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.sell_rounded),
          label: const Text('Sell Item',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          elevation: 4,
        ),
        body: Column(
            children: [
              _buildSearchBar(context, theme),
              _buildCategories(ref, theme),
              _buildSubcategories(ref, theme),
              const SizedBox(height: 8),
              Expanded(
                child: productsAsync.when(
                  data: (products) => _buildProductGrid(products, theme),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, stack) => Center(child: Text('Error: $err')),
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildSearchBar(BuildContext context, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: TextField(
        onChanged: (value) =>
            ref.read(marketplaceSearchQueryProvider.notifier).state = value,
        style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: 'Search electronics, fashion…',
          hintStyle: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              fontSize: 15,
              fontWeight: FontWeight.w600),
          prefixIcon: Icon(Icons.search_rounded,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4), size: 22),
          filled: true,
          fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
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

  Widget _buildCategories(WidgetRef ref, ThemeData theme) {
    final categories = [
      ('All Items', Icons.grid_view_rounded),
      ('Electronics', Icons.devices_rounded),
      ('Vehicles', Icons.directions_car_rounded),
      ('Fashion', Icons.checkroom_rounded),
      ('Home', Icons.chair_rounded),
      ('Beauty', Icons.spa_rounded),
      ('Food & Drinks', Icons.restaurant_rounded),
      ('Services', Icons.build_rounded),
      ('Furniture', Icons.weekend_rounded),
      ('Sport', Icons.sports_basketball_rounded),
      ('Books', Icons.menu_book_rounded),
      ('General', Icons.category_rounded),
    ];
    final selectedCategory = ref.watch(marketplaceCategoryProvider);

    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final (label, icon) = categories[index];
          final isSelected = selectedCategory == label;
          return GestureDetector(
            onTap: () {
              // Reset subcategory when changing category
              ref.read(marketplaceCategoryProvider.notifier).state = label;
              ref.read(marketplaceSubcategoryProvider.notifier).state = null;
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.colorScheme.primary
                    : (theme.brightness == Brightness.dark
                        ? const Color(0xFF1E293B)
                        : Colors.white),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: 14,
                      color: isSelected
                          ? Colors.white
                          : theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      fontWeight:
                          isSelected ? FontWeight.w900 : FontWeight.w700,
                      fontSize: 11,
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

  Widget _buildSubcategories(WidgetRef ref, ThemeData theme) {
    final selectedCategory = ref.watch(marketplaceCategoryProvider);
    final selectedSub = ref.watch(marketplaceSubcategoryProvider);
    final subs = _subcategoryMap[selectedCategory];

    if (subs == null || subs.isEmpty) return const SizedBox.shrink();

    final isDark = theme.brightness == Brightness.dark;

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 0, 6),
            child: Text(
              'Popular Categories',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                letterSpacing: 0.8,
              ),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: subs.length + 1, // +1 for "All" chip
              itemBuilder: (context, index) {
                final isAll = index == 0;
                final label = isAll ? 'All' : subs[index - 1];
                final isSelected =
                    isAll ? selectedSub == null : selectedSub == label;

                return GestureDetector(
                  onTap: () {
                    ref.read(marketplaceSubcategoryProvider.notifier).state =
                        isAll ? null : label;
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.colorScheme.secondary
                          : (isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(20),
                      border: isSelected
                          ? null
                          : Border.all(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.08),
                            ),
                      boxShadow: [],
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            isSelected ? FontWeight.w900 : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildProductGrid(List<Product> products, ThemeData theme) {
    if (products.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.shopping_basket_rounded,
                      size: 64,
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.1)),
                ),
                const SizedBox(height: 24),
                Text(
                  'No products yet',
                  style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w900,
                      fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  'Start your selling journey by adding your first product!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w500,
                      fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final chunkedProducts = <List<Product>>[];
    for (var i = 0; i < products.length; i += 10) {
      chunkedProducts.add(
        products.sublist(
            i, i + 10 > products.length ? products.length : i + 10),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
      physics: const BouncingScrollPhysics(),
      itemCount: chunkedProducts.length,
      separatorBuilder: (context, index) => const SizedBox(height: 24),
      itemBuilder: (context, index) {
        final lineProducts = chunkedProducts[index];
        return SizedBox(
          height: 250, // Fixed height for each row
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: lineProducts.length,
            separatorBuilder: (context, i) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              return SizedBox(
                width: 160, // Fixed width for each product card
                child: _ProductCard(product: lineProducts[i]),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProductCard extends ConsumerWidget {
  final Product product;
  const _ProductCard({required this.product});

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
                Navigator.pop(context);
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
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final sellerMap = ref.watch(sellerProfilesMapProvider).valueOrNull ?? {};
    final sellerName =
        sellerMap[product.sellerId]?['displayName'] ?? 'Loading...';

    return GestureDetector(
      onLongPress: product.sellerId == ref.watch(currentUserProvider)?.id
          ? () => _showDeleteDialog(context, ref, product.id)
          : null,
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProductDetailsScreen(product: product))),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ──
            Expanded(
              flex: 6,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(22)),
                    child: Hero(
                      tag: product.images.isNotEmpty
                          ? product.images.first
                          : 'product_${product.id}',
                      child: CachedNetworkImage(
                        imageUrl: product.images.isNotEmpty
                            ? product.images.first
                            : '',
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorWidget: (_, __, ___) => Container(
                          color: isDark
                              ? const Color(0xFF273449)
                              : const Color(0xFFF1F5F9),
                          child: Icon(Icons.image_outlined,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.25),
                              size: 36),
                        ),
                      ),
                    ),
                  ),
                  // Wishlist button
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black38
                            : Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.favorite_border_rounded,
                          size: 16, color: Color(0xFFFF008A)),
                    ),
                  ),
                  // Hot deal badge
                  if (product.stockQuantity != null && product.stockQuantity == 0)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('SOLD OUT',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w900)),
                      ),
                    )
                  else if (product.price < 50000)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFFFF7A00), Color(0xFFFF008A)]),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('🔥 DEAL',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                  // Add to cart
                  if (product.stockQuantity == null || product.stockQuantity! > 0)
                    Positioned(
                      bottom: 10,
                      right: 10,
                        child: Consumer(
                        builder: (context, ref, _) => GestureDetector(
                          onTap: () async {
                            String? selectedSize;
                            if (product.availableSizes.isNotEmpty) {
                              selectedSize = await showDialog<String>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                  title: const Text('Select Size', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                                  content: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: product.availableSizes.map((size) => GestureDetector(
                                      onTap: () => Navigator.pop(context, size),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
                                        ),
                                        child: Text(size, style: TextStyle(fontWeight: FontWeight.w900, color: theme.colorScheme.primary)),
                                      ),
                                    )).toList(),
                                  ),
                                ),
                              );
                              if (selectedSize == null) return; // Cancelled
                            }

                            ref.read(cartProvider.notifier).addToCart(product, selectedSize: selectedSize);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('${product.name}${selectedSize != null ? " (Size $selectedSize)" : ""} added to cart!'),
                              duration: const Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                            ));
                          },
                          child: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                  colors: [Color(0xFF007AFF), Color(0xFF6366F1)]),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [],
                            ),
                            child: const Icon(Icons.add_shopping_cart_rounded,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // ── Details ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: -0.2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.category,
                    style: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.45),
                        fontSize: 10,
                        fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${product.price.toStringAsFixed(0)} RWF',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                      if (product.oldPrice != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${product.oldPrice!.toStringAsFixed(0)} RWF',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.person_rounded,
                            size: 10, color: theme.colorScheme.primary),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          sellerName,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
}


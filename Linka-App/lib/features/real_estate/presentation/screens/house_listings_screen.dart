import 'package:flutter/material.dart';
import 'house_details_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/house_repository.dart';
import '../../domain/house.dart';
import 'add_house_screen.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../core/navigation/navigation_provider.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/localization/app_translations.dart';

class HouseListingsScreen extends ConsumerStatefulWidget {
  const HouseListingsScreen({super.key});

  @override
  ConsumerState<HouseListingsScreen> createState() =>
      _HouseListingsScreenState();
}

class _HouseListingsScreenState extends ConsumerState<HouseListingsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final housesAsync = ref.watch(housesListProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(lang, key);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 70,
          leading: LinkaBackButton(
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                ref.read(navigationProvider.notifier).state = 0;
              }
            },
          ),
          title: Text(
            'Real Estate',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              letterSpacing: -0.5,
            ),
          ),
          centerTitle: true,
          actions: const [
            SizedBox(width: 48), // Balance leading
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddHouseScreen())),
          backgroundColor: const Color(0xFFFF7A00),
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Icons.add_rounded),
          label: Text(t('post'),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          elevation: 4,
        ),
        body: Column(
            children: [
              _buildSearchBar(theme),
              _buildCategories(ref, theme),
              const SizedBox(height: 8),
              Expanded(
                child: housesAsync.when(
                  data: (houses) => _buildHouseList(context, houses, theme),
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

  Widget _buildSearchBar(ThemeData theme) {
    final lang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(lang, key);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: TextField(
        onChanged: (val) => ref.read(houseSearchQueryProvider.notifier).state = val,
        style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: t('search_house_hint'), // Use translation if possible, else hardcode
          hintStyle: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              fontSize: 15,
              fontWeight: FontWeight.w600),
          prefixIcon: Icon(Icons.search_rounded,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              size: 22),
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
      ('All', Icons.home_work_rounded),
      ('House', Icons.house_rounded),
      ('Land', Icons.landscape_rounded),
      ('Commercial', Icons.business_rounded),
      ('Apartments', Icons.apartment_rounded),
      ('Office', Icons.work_outline_rounded),
      ('Warehouse', Icons.warehouse_rounded),
      ('Farm', Icons.agriculture_rounded),
      ('Guest House', Icons.hotel_rounded),
      ('Rent', Icons.key_rounded),
      ('Sale', Icons.sell_rounded),
    ];
    final selectedCategory = ref.watch(houseCategoryProvider);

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
            onTap: () => ref.read(houseCategoryProvider.notifier).state = label,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFFF7A00)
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

  Widget _buildHouseList(
      BuildContext context, List<House> houses, ThemeData theme) {
    if (houses.isEmpty) {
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
                  child: Icon(Icons.villa_rounded,
                      size: 64,
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.1)),
                ),
                const SizedBox(height: 24),
                Text(
                  'No properties here yet',
                  style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w900,
                      fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  'Be the first to post a property in this category!',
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 1;
        if (width > 1200) {
          crossAxisCount = 3;
        } else if (width > 800) {
          crossAxisCount = 2;
        }

        if (crossAxisCount == 1) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            physics: const BouncingScrollPhysics(),
            itemCount: houses.length,
            itemBuilder: (context, index) => _HouseCard(house: houses[index]),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          physics: const BouncingScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 0.85,
            crossAxisSpacing: 16,
            mainAxisSpacing: 0,
          ),
          itemCount: houses.length,
          itemBuilder: (context, index) => _HouseCard(house: houses[index]),
        );
      },
    );
  }
}

class _HouseCard extends ConsumerWidget {
  final House house;
  const _HouseCard({required this.house});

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
                Navigator.pop(context);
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return InkWell(
      onLongPress: house.ownerId == ref.watch(currentUserProvider)?.id
          ? () => _showDeleteDialog(context, ref, house.id)
          : null,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => HouseDetailsScreen(house: house),
          ),
        );
      },
      borderRadius: BorderRadius.circular(28),
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ──
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  child: Hero(
                    tag: house.images.isNotEmpty
                        ? house.images.first
                        : 'house_${house.id}_0',
                    child: CachedNetworkImage(
                      imageUrl:
                          house.images.isNotEmpty ? house.images.first : '',
                      height: MediaQuery.of(context).size.height * 0.24,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        height: MediaQuery.of(context).size.height * 0.24,
                        color: isDark
                            ? const Color(0xFF273449)
                            : const Color(0xFFF1F5F9),
                        child: const Icon(Icons.villa_outlined,
                            color: Colors.grey, size: 56),
                      ),
                    ),
                  ),
                ),
                // Price chip
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFFF7A00), Color(0xFFFF008A)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${house.price.toStringAsFixed(0)} RWF',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 11),
                    ),
                  ),
                ),
                // Wishlist
                Positioned(
                  top: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black38
                            : Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.favorite_border_rounded,
                        color: Color(0xFFFF008A), size: 20),
                  ),
                ),
                // Category / verified badge
                Positioned(
                  bottom: 14,
                  right: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_rounded,
                            color: Color(0xFF10B981), size: 12),
                        const SizedBox(width: 4),
                        Text(
                          house.category,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // ── Details ──
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    house.title,
                    style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        letterSpacing: -0.4),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          size: 16, color: Color(0xFFFF7A00)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          house.location,
                          style: TextStyle(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                              fontSize: 12,
                              fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Feature row
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              if (house.bedrooms != null) ...[
                                _buildFeatureChip(Icons.bed_outlined,
                                    '${house.bedrooms} Beds', theme, isDark),
                                const SizedBox(width: 8),
                              ],
                              if (house.bathrooms != null) ...[
                                _buildFeatureChip(Icons.bathtub_outlined,
                                    '${house.bathrooms} Baths', theme, isDark),
                                const SizedBox(width: 8),
                              ],
                              if (house.area != null)
                                _buildFeatureChip(
                                    Icons.square_foot_rounded,
                                    '${house.area!.toStringAsFixed(0)}m²',
                                    theme,
                                    isDark),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFFFF7A00), Color(0xFFFF008A)]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text('View',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 12)),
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

  Widget _buildFeatureChip(
      IconData icon, String label, ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF273449) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 13,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}


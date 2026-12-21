import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/product.dart';
import '../../../core/data_saver/data_saver_repository.dart';

final marketplaceRepositoryProvider =
    Provider((ref) => MarketplaceRepository(ref));

final marketplaceCategoryProvider = StateProvider<String>((ref) => 'All Items');

/// Holds the active subcategory chip — null means "All" within the category.
final marketplaceSubcategoryProvider = StateProvider<String?>((ref) => null);

final productLikesProvider =
    FutureProvider.family<int, String>((ref, productId) async {
  return ref
      .watch(marketplaceRepositoryProvider)
      .getProductLikesCount(productId);
});

final isProductLikedProvider =
    FutureProvider.family<bool, String>((ref, productId) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return false;
  return ref
      .watch(marketplaceRepositoryProvider)
      .isProductLiked(productId, userId);
});

final marketplaceSearchQueryProvider = StateProvider<String>((ref) => '');

final rawProductsProvider = FutureProvider<List<Product>>((ref) async {
  final repository = ref.watch(marketplaceRepositoryProvider);
  final category = ref.watch(marketplaceCategoryProvider);
  return repository.getProducts(category: category);
});

final sellerProfilesMapProvider =
    FutureProvider<Map<String, Map<String, String>>>((ref) async {
  final products = await ref.watch(rawProductsProvider.future);
  final sellerIds = products.map((p) => p.sellerId).toSet().toList();

  Map<String, Map<String, String>> sellerProfiles = {};
  if (sellerIds.isEmpty) return sellerProfiles;

  try {
    final profilesResponse = await Supabase.instance.client
        .from('profiles')
        .select('id, username, full_name')
        .inFilter('id', sellerIds);

    for (var profile in profilesResponse as List<dynamic>) {
      final id = profile['id'] as String;
      final rawUsername = profile['username'] as String?;
      final rawFullName = profile['full_name'] as String?;

      final fullNameStr = rawFullName?.toLowerCase() ?? '';
      final usernameStr = rawUsername?.toLowerCase() ?? '';

      final displayName = (rawUsername != null && rawUsername.isNotEmpty)
          ? rawUsername
          : (rawFullName ?? 'Unknown Seller');

      sellerProfiles[id] = {
        'searchString': '$fullNameStr $usernameStr',
        'displayName': displayName,
      };
    }
  } catch (e) {
    // Silently continue if fetching profiles fails
  }
  return sellerProfiles;
});

final productsListProvider = FutureProvider<List<Product>>((ref) async {
  var products = await ref.watch(rawProductsProvider.future);
  final searchQuery =
      ref.watch(marketplaceSearchQueryProvider).toLowerCase().trim();
  final subcategory = ref.watch(marketplaceSubcategoryProvider);

  // Filter by subcategory first (local, no extra DB call)
  if (subcategory != null) {
    products = products
        .where((p) => p.subcategory?.toLowerCase() == subcategory.toLowerCase())
        .toList();
  }

  if (searchQuery.isEmpty) return products;

  // Utilize the cached seller profiles map to prevent excess database calls
  final sellerProfiles = await ref.watch(sellerProfilesMapProvider.future);

  // Filter products locally by name, category, subcategory, price, and seller's name
  return products.where((product) {
    if (product.name.toLowerCase().contains(searchQuery)) return true;
    if (product.category.toLowerCase().contains(searchQuery)) return true;
    if ((product.subcategory ?? '').toLowerCase().contains(searchQuery)) {
      return true;
    }
    if (product.price.toString().contains(searchQuery)) return true;
    final sellerInfo = sellerProfiles[product.sellerId]?['searchString'] ?? '';
    if (sellerInfo.contains(searchQuery)) return true;
    return false;
  }).toList();
});

final sellerProductsProvider =
    FutureProvider.family<List<Product>, String>((ref, sellerId) async {
  return ref.watch(marketplaceRepositoryProvider).getProductsBySeller(sellerId);
});

class MarketplaceRepository {
  final Ref _ref;
  MarketplaceRepository(this._ref);

  final _supabase = Supabase.instance.client;

  Future<List<Product>> getProducts(
      {String? category, int limit = 10, int offset = 0}) async {
    try {
      // Record usage for fetching products (~10KB-20KB)
      _ref.read(dataSaverProvider.notifier).addUsage(0.02);

      var query = _supabase.from('products').select();

      if (category != null && category != 'All Items') {
        query = query.eq('category', category);
      }

      final response = await query
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return (response as List).map((json) => Product.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> addProduct(Product product) async {
    _ref.read(dataSaverProvider.notifier).addUsage(0.01);
    await _supabase.from('products').insert(product.toJson());
  }

  Future<List<String>> uploadProductImages(List<dynamic> files) async {
    final List<String> imageUrls = [];
    for (final file in files) {
      if (file is String && file.startsWith('http')) {
        imageUrls.add(file);
        continue;
      }

      // Track upload size
      if (file is File) {
        final sizeMB = await file.length() / (1024 * 1024);
        _ref.read(dataSaverProvider.notifier).addUsage(sizeMB);
      }

      final fileName =
          'product_${DateTime.now().millisecondsSinceEpoch}_${files.indexOf(file)}.png';
      final path = 'products/$fileName';

      await _supabase.storage.from('ads').upload(path, file);
      final url = _supabase.storage.from('ads').getPublicUrl(path);
      imageUrls.add(url);
    }
    return imageUrls;
  }

  Future<void> updateProduct(Product product) async {
    _ref.read(dataSaverProvider.notifier).addUsage(0.01);
    await _supabase.from('products').update(product.toJson()).eq('id', product.id);
  }

  Future<void> deleteProduct(String productId) async {
    await _supabase.from('products').delete().eq('id', productId);
  }

  Future<void> incrementProductView(String productId) async {
    await _supabase.rpc(
      'increment_product_views',
      params: {'product_id': productId},
    );
  }

  Future<List<Product>> getProductsBySeller(String sellerId) async {
    try {
      _ref.read(dataSaverProvider.notifier).addUsage(0.01);
      final response = await _supabase
          .from('products')
          .select()
          .eq('seller_id', sellerId)
          .order('created_at', ascending: false);
      return (response as List).map((json) => Product.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<bool> isProductLiked(String productId, String userId) async {
    final response = await _supabase
        .from('product_likes')
        .select()
        .eq('product_id', productId)
        .eq('user_id', userId)
        .maybeSingle();
    return response != null;
  }

  Future<int> getProductLikesCount(String productId) async {
    final response = await _supabase
        .from('product_likes')
        .select('user_id')
        .eq('product_id', productId);
    return (response as List).length;
  }

  Future<bool> toggleProductLike(String productId, String userId) async {
    final isLiked = await isProductLiked(productId, userId);
    if (isLiked) {
      await _supabase
          .from('product_likes')
          .delete()
          .eq('product_id', productId)
          .eq('user_id', userId);
      return false;
    } else {
      await _supabase.from('product_likes').insert({
        'product_id': productId,
        'user_id': userId,
      });
      return true;
    }
  }
}


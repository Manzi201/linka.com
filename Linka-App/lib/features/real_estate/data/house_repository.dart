import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/house.dart';

final houseRepositoryProvider = Provider((ref) => HouseRepository());

final houseCategoryProvider = StateProvider<String>((ref) => 'All');

final houseLikesProvider =
    FutureProvider.family<int, String>((ref, houseId) async {
  return ref.watch(houseRepositoryProvider).getHouseLikesCount(houseId);
});

final isHouseLikedProvider =
    FutureProvider.family<bool, String>((ref, houseId) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return false;
  return ref.watch(houseRepositoryProvider).isHouseLiked(houseId, userId);
});

final houseSearchQueryProvider = StateProvider<String>((ref) => '');

final housesListProvider = FutureProvider<List<House>>((ref) async {
  final repository = ref.watch(houseRepositoryProvider);
  final category = ref.watch(houseCategoryProvider);
  final search = ref.watch(houseSearchQueryProvider).trim().toLowerCase();

  final houses = await repository.getHouses(category: category);

  if (search.isEmpty) return houses;

  return houses.where((h) {
    if (h.title.toLowerCase().contains(search)) return true;
    if (h.location.toLowerCase().contains(search)) return true;
    if (h.category.toLowerCase().contains(search)) return true;
    if (h.price.toString().contains(search)) return true;
    return false;
  }).toList();
});

final sellerHousesProvider =
    FutureProvider.family<List<House>, String>((ref, ownerId) async {
  return ref.watch(houseRepositoryProvider).getHousesByOwner(ownerId);
});

class HouseRepository {
  final _supabase = Supabase.instance.client;

  Future<List<House>> getHouses({String? category}) async {
    try {
      var query = _supabase.from('houses').select();

      if (category != null && category != 'All') {
        query = query.eq('category', category);
      }

      final response = await query.order('created_at', ascending: false);

      return (response as List).map((json) => House.fromJson(json)).toList();
    } catch (e) {
      // In a real app, you would handle this more gracefully
      return [];
    }
  }

  Future<void> addHouse(House house) async {
    await _supabase.from('houses').insert(house.toJson());
  }

  Future<List<String>> uploadImages(List<dynamic> files) async {
    final List<String> imageUrls = [];
    for (final file in files) {
      final fileName =
          'house_${DateTime.now().millisecondsSinceEpoch}_${files.indexOf(file)}.png';
      final path = 'houses/$fileName';

      // Handle both File (mobile) and Uint8List (web) if necessary,
      // but for now assume File as per common mobile-first flutter
      await _supabase.storage.from('ads').upload(path, file);
      final url = _supabase.storage.from('ads').getPublicUrl(path);
      imageUrls.add(url);
    }
    return imageUrls;
  }

  Future<List<House>> getHousesByOwner(String ownerId) async {
    try {
      final response = await _supabase
          .from('houses')
          .select()
          .eq('owner_id', ownerId)
          .order('created_at', ascending: false);
      return (response as List).map((json) => House.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> updateHouse(House house) async {
    await _supabase.from('houses').update(house.toJson()).eq('id', house.id);
  }

  Future<void> deleteHouse(String houseId) async {
    await _supabase.from('houses').delete().eq('id', houseId);
  }

  Future<bool> isHouseLiked(String houseId, String userId) async {
    final response = await _supabase
        .from('house_likes')
        .select()
        .eq('house_id', houseId)
        .eq('user_id', userId)
        .maybeSingle();
    return response != null;
  }

  Future<int> getHouseLikesCount(String houseId) async {
    final response = await _supabase
        .from('house_likes')
        .select('user_id')
        .eq('house_id', houseId);
    return (response as List).length;
  }

  Future<bool> toggleHouseLike(String houseId, String userId) async {
    final isLiked = await isHouseLiked(houseId, userId);
    if (isLiked) {
      await _supabase
          .from('house_likes')
          .delete()
          .eq('house_id', houseId)
          .eq('user_id', userId);
      return false;
    } else {
      await _supabase.from('house_likes').insert({
        'house_id': houseId,
        'user_id': userId,
      });
      return true;
    }
  }
}


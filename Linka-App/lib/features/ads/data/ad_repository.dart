import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/ad.dart';

final adRepositoryProvider = Provider((ref) => AdRepository());

final userAdsProvider = FutureProvider<List<Ad>>((ref) async {
  final repository = ref.watch(adRepositoryProvider);
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  return repository.getUserAds(userId);
});

class AdRepository {
  final _supabase = Supabase.instance.client;

  Future<List<Ad>> getUserAds(String userId) async {
    try {
      final response = await _supabase
          .from('ads')
          .select()
          .eq('user_id', userId)
          .order('start_date', ascending: false);

      return (response as List).map((json) => Ad.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> createAd(Ad ad) async {
    await _supabase.from('ads').insert(ad.toJson());
  }

  Future<List<Ad>> getActiveAds() async {
    try {
      final response = await _supabase
          .from('ads')
          .select()
          .eq('is_active', true)
          .gte('end_date', DateTime.now().toUtc().toIso8601String());

      return (response as List).map((json) => Ad.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }
}


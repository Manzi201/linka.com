import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../domain/video.dart';

final socialRepositoryProvider = Provider((ref) => SocialRepository());

final videosListProvider = FutureProvider<List<Video>>((ref) async {
  final repository = ref.watch(socialRepositoryProvider);
  return repository.getVideos();
});

class SocialRepository {
  final _supabase = Supabase.instance.client;

  Future<List<Video>> getVideos() async {
    try {
      final response = await _supabase
          .from('videos')
          .select(
              '*, profiles!user_id(username, profile_image, is_verified, location)')
          .order('created_at', ascending: false);

      return (response as List).map((json) => Video.fromJson(json)).toList();
    } catch (e) {
      throw 'Failed to load videos: $e';
    }
  }

  Future<void> likeVideo(String videoId, int currentLikes,
      {bool unlike = false}) async {
    await _supabase.from('videos').update({
      'likes':
          unlike ? (currentLikes > 0 ? currentLikes - 1 : 0) : currentLikes + 1
    }).eq('id', videoId);
  }

  Future<void> recordView(String videoId, int currentViews) async {
    await _supabase
        .from('videos')
        .update({'views': currentViews + 1}).eq('id', videoId);
  }

  Future<void> deleteVideo(String videoId) async {
    await _supabase.from('videos').delete().eq('id', videoId);
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    try {
      final response = await _supabase
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(50);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      return [];
    }
  }

  Future<void> markNotificationAsSeen(String id) async {
    await _supabase
        .from('notifications')
        .update({'is_seen': true}).eq('id', id);
  }

  Future<void> markAllNotificationsAsSeen(String userId) async {
    await _supabase
        .from('notifications')
        .update({'is_seen': true})
        .eq('user_id', userId)
        .eq('is_seen', false);
  }

  Future<void> deleteNotification(String id) async {
    await _supabase.from('notifications').delete().eq('id', id);
  }

  Stream<int> getUnreadNotificationsCount(String userId) {
    return _supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .map((data) => data.where((n) => n['is_seen'] == false).length)
        .handleError((e) {
          debugPrint('Unread notifications stream error: $e');
          return 0;
        });
  }

  Future<void> createNotification({
    required String userId,
    required String actorId,
    required String type,
    required String title,
    required String subtitle,
  }) async {
    await _supabase.from('notifications').insert({
      'user_id': userId,
      'actor_id': actorId,
      'type': type,
      'title': title,
      'subtitle': subtitle,
      'is_seen': false,
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}

final unreadNotificationsCountProvider =
    StreamProvider.family<int, String>((ref, userId) {
  return ref
      .watch(socialRepositoryProvider)
      .getUnreadNotificationsCount(userId);
});

final notificationsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(socialRepositoryProvider).getNotifications();
});

// To handle Dismissible without crashes by tracking local deletions synchronously
final deletedNotificationsProvider = StateProvider<Set<String>>((ref) => {});
final deletedVideosProvider = StateProvider<Set<String>>((ref) => {});


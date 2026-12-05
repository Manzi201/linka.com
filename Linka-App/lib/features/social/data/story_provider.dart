// ignore_for_file: avoid_print
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Story {
  final String id;
  final String userId;
  final String? username;
  final String? profileImage;
  final String type; // 'video', 'audio', 'image'
  final String url;
  final DateTime createdAt;
  final int likesCount;
  final String? caption;
  final String? audioUrl;

  Story({
    required this.id,
    required this.userId,
    this.username,
    this.profileImage,
    required this.type,
    required this.url,
    required this.createdAt,
    this.likesCount = 0,
    this.caption,
    this.audioUrl,
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    final profileData = json['profiles'];
    Map<String, dynamic>? profile;

    if (profileData is List && profileData.isNotEmpty) {
      profile = profileData.first as Map<String, dynamic>;
    } else if (profileData is Map<String, dynamic>) {
      profile = profileData;
    }

    return Story(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      username: profile?['username'] as String?,
      profileImage: profile?['profile_image'] as String?,
      type: json['type'] as String,
      url: json['url'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      likesCount: json['likes_count'] ?? 0,
      caption: json['caption'] as String?,
      audioUrl: json['audio_url'] as String?,
    );
  }

  Story copyWith({int? likesCount}) {
    return Story(
      id: id,
      userId: userId,
      username: username,
      profileImage: profileImage,
      type: type,
      url: url,
      createdAt: createdAt,
      likesCount: likesCount ?? this.likesCount,
      caption: caption,
      audioUrl: audioUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'type': type,
      'url': url,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'caption': caption,
      'audio_url': audioUrl,
    };
  }

  bool get isExpired =>
      DateTime.now().toUtc().difference(createdAt.toUtc()).inHours >= 24;
}

class StoryNotifier extends StateNotifier<List<Story>> {
  StoryNotifier() : super([]) {
    fetchStories();
  }

  final _supabase = Supabase.instance.client;

  Future<void> fetchStories() async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) return;

      final twentyFourHoursAgo =
          DateTime.now().subtract(const Duration(hours: 24));

      // 1. Get mutual follows
      // A mutual follow exists if A follows B AND B follows A.
      final followsData = await _supabase
          .from('follows')
          .select('follower_id, following_id')
          .or('follower_id.eq.$currentUserId,following_id.eq.$currentUserId');

      final List<dynamic> matches = followsData as List;
      final Set<String> followedByMe = {};
      final Set<String> followingMe = {};

      for (var f in matches) {
        if (f['follower_id'] == currentUserId) {
          followedByMe.add(f['following_id']);
        } else if (f['following_id'] == currentUserId) {
          followingMe.add(f['follower_id']);
        }
      }

      final List<String> mutualIds =
          followedByMe.where((id) => followingMe.contains(id)).toList();

      // Include my own ID to see my own stories
      mutualIds.add(currentUserId);

      final response = await _supabase
          .from('stories')
          .select('*, profiles!user_id(username, profile_image)')
          .inFilter('user_id', mutualIds)
          .gte('created_at', twentyFourHoursAgo.toIso8601String())
          .order('created_at', ascending: false);

      final stories =
          (response as List).map((json) => Story.fromJson(json)).toList();
      state = stories;
    } catch (e) {
      print('Error fetching stories: $e');
    }
  }

  Future<void> addStory(Story story) async {
    try {
      // Optimistic update
      state = [story, ...state];

      await _supabase.from('stories').insert(story.toJson());
    } catch (e) {
      print('Error adding story: $e');
      // Revert if failed
      state = state.where((s) => s.id != story.id).toList();
    }
  }

  Future<void> deleteStory(String storyId) async {
    try {
      state = state.where((s) => s.id != storyId).toList();
      await _supabase.from('stories').delete().eq('id', storyId);
    } catch (e) {
      print('Error deleting story: $e');
      fetchStories(); // Refresh to ensure consistency
    }
  }

  void removeExpired() {
    state = state.where((s) => !s.isExpired).toList();
  }

  Future<void> toggleLike(String storyId, String userId) async {
    final storyIndex = state.indexWhere((s) => s.id == storyId);
    if (storyIndex < 0) return;

    final story = state[storyIndex];

    try {
      final existingLike = await _supabase
          .from('story_likes')
          .select('user_id')
          .eq('story_id', storyId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existingLike == null) {
        // Like
        state = [
          for (int i = 0; i < state.length; i++)
            if (i == storyIndex)
              story.copyWith(likesCount: story.likesCount + 1)
            else
              state[i]
        ];
        await _supabase
            .from('story_likes')
            .insert({'story_id': storyId, 'user_id': userId});
        await _supabase
            .rpc('increment_story_likes', params: {'story_uuid': storyId});
      } else {
        // Unlike
        state = [
          for (int i = 0; i < state.length; i++)
            if (i == storyIndex)
              story.copyWith(
                  likesCount: (story.likesCount - 1).clamp(0, 999999))
            else
              state[i]
        ];
        await _supabase
            .from('story_likes')
            .delete()
            .eq('story_id', storyId)
            .eq('user_id', userId);
        await _supabase
            .rpc('decrement_story_likes', params: {'story_uuid': storyId});
      }
    } catch (e) {
      print('Error toggling like: $e');
      fetchStories(); // Revert on error
    }
  }
}

final storyProvider = StateNotifierProvider<StoryNotifier, List<Story>>((ref) {
  return StoryNotifier();
});


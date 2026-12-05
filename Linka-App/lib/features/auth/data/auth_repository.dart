import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/universal_storage_service.dart';
import 'package:google_sign_in/google_sign_in.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository());

final authStateProvider = StreamProvider<AuthState>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange;
});

final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider).asData?.value;
  return authState?.session?.user ?? Supabase.instance.client.auth.currentUser;
});

final userProfileProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, userId) {
  return ref.read(authRepositoryProvider).getProfile(userId);
});

final userProfileStreamProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, userId) {
  return ref.read(authRepositoryProvider).getProfileStream(userId);
});

/// Thrown when the user cancels the Google Sign-In flow — not a real error.
class GoogleSignInCancelledException implements Exception {}

class GoogleSignInException implements Exception {
  final String message;
  final Object? cause;

  GoogleSignInException(this.message, [this.cause]);

  @override
  String toString() {
    if (cause == null) return message;
    return '$message (${cause.toString()})';
  }
}

// Web Client ID from Supabase Dashboard → Authentication → Providers → Google → Client ID
// This must match exactly what is configured in Supabase Google provider
const String googleWebClientId =
    '339152717281-9hi68jg1icop9vhqf643lgn27mr7fnl2.apps.googleusercontent.com';

class AuthRepository {
  final _supabase = Supabase.instance.client;

  Future<AuthResponse> signInWithIdToken({required String idToken}) async {
    final response = await _supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    if (response.user != null) {
      await _ensureProfileExists(response.user!.id);
    }
    return response;
  }

  static bool _googleInitialized = false;

  Future<AuthResponse> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await googleSignIn.initialize(serverClientId: googleWebClientId);
      _googleInitialized = true;
    }

    try {
      const scopes = ['email', 'profile', 'openid'];
      final GoogleSignInAccount googleUser = await googleSignIn.authenticate(
        scopeHint: scopes,
      );

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;

      // In google_sign_in v7+, accessToken is managed via authorizationClient
      final authClient = googleUser.authorizationClient;
      var authorization = await authClient.authorizationForScopes(scopes);
      authorization ??= await authClient.authorizeScopes(scopes);
      final accessToken = authorization.accessToken;

      if (idToken == null) {
        throw GoogleSignInException(
          'No ID Token found. Please check your internet connection and project configuration.',
        );
      }

      final response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      if (response.user != null) {
        await _ensureProfileExists(response.user!.id);
      }

      return response;
    } catch (e) {
      if (e is GoogleSignInCancelledException) rethrow;
      final message = e.toString().toLowerCase();
      if (message.contains('canceled') || message.contains('cancelled')) {
        throw GoogleSignInCancelledException();
      }
      throw GoogleSignInException(
        'An error occurred during Google Sign in: $e',
        e,
      );
    }
  }

  Future<Map<String, dynamic>?> getProfile(String userId) async {
    try {
      final response = await _supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      return response;
    } catch (e) {
      return null;
    }
  }

  Stream<Map<String, dynamic>?> getProfileStream(String userId) {
    return _supabase
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((data) => data.isNotEmpty ? data.first : null)
        .handleError((e) {
          // Suppress Realtime subscription errors (e.g., timedOut) to avoid red screen
          return null;
        });
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
    required String phone,
    String? gender,
    String? birthdate,
    String? referralCode,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: 'io.supabase.flutter://login-callback/',
      data: {
        'username': username,
        'phone': phone,
        'gender': gender,
        'birthdate': birthdate,
        'referred_by': referralCode,
        'earnings': 0,
      },
    );
    return response;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: 'io.supabase.flutter://reset-callback/',
    );
  }

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> updateProfile({
    String? username,
    String? fullName,
    String? bio,
    String? location,
    String? specialization,
    int? experienceYears,
    File? imageFile,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    String? imageUrl;
    if (imageFile != null) {
      final fileName =
          'profile_${user.id}_${DateTime.now().millisecondsSinceEpoch}.png';

      // Use UniversalStorageService (Cloudflare R2 + fallback)
      imageUrl = await UniversalStorageService.uploadFile(
        file: imageFile,
        fileName: fileName,
        bucket: 'profile_images',
      );
    }

    final Map<String, dynamic> updates = {};
    if (username != null) updates['username'] = username;
    if (fullName != null) updates['full_name'] = fullName;
    if (bio != null) updates['bio'] = bio;
    if (location != null) updates['location'] = location;
    if (specialization != null) updates['specialization'] = specialization;
    if (experienceYears != null) updates['experience_years'] = experienceYears;
    if (imageUrl != null) updates['profile_image'] = imageUrl;

    if (updates.isNotEmpty) {
      // Update Auth Metadata for consistency
      final authUpdates = <String, dynamic>{};
      if (username != null) authUpdates['username'] = username;
      if (fullName != null) authUpdates['full_name'] = fullName;
      if (imageUrl != null) authUpdates['profile_image'] = imageUrl;

      if (authUpdates.isNotEmpty) {
        await _supabase.auth.updateUser(
          UserAttributes(data: authUpdates),
        );
      }

      // Update public.profiles table for the main application state
      await _supabase.from('profiles').update(updates).eq('id', user.id);
    }
  }

  Future<void> followUser(String followerId, String followingId) async {
    try {
      // Ensure the follower's profile exists to avoid FK violations in the 'follows' table
      await _ensureProfileExists(followerId);

      await _supabase.from('follows').insert({
        'follower_id': followerId,
        'following_id': followingId,
      });
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        // Unique constraint violation: already following, so ignore the error.
        return;
      }
      rethrow;
    }
  }

  /// Ensures a profile exists in the 'profiles' table for the given userId.
  /// If it doesn't exist, it creates one from the Auth metadata.
  Future<void> _ensureProfileExists(String userId) async {
    try {
      final profile = await getProfile(userId);
      if (profile == null) {
        final user = _supabase.auth.currentUser;
        if (user != null && user.id == userId) {
          // Create the missing profile from auth metadata
          await _supabase.from('profiles').insert({
            'id': userId,
            'email': user.email ?? '',
            'full_name': user.userMetadata?['full_name'] ??
                user.userMetadata?['username'] ??
                user.email?.split('@').first ??
                'User_${userId.substring(0, 5)}',
            'username': user.userMetadata?['username'] ??
                user.email?.split('@').first ??
                'User_${userId.substring(0, 5)}',
            'profile_image': user.userMetadata?['profile_image'],
            'phone': user.userMetadata?['phone'],
            'role': 'user',
            'is_verified': false,
            'is_featured': true,
          });
        }
      }
    } catch (e) {
      debugPrint('Error ensuring profile exists: $e');
      // We don't rethrow here so we can still try the follow (it will fail anyway if still missing)
    }
  }

  Future<void> unfollowUser(String followerId, String followingId) async {
    await _supabase.from('follows').delete().match({
      'follower_id': followerId,
      'following_id': followingId,
    });
  }

  Future<bool> isFollowing(String followerId, String followingId) async {
    final response = await _supabase
        .from('follows')
        .select()
        .eq('follower_id', followerId)
        .eq('following_id', followingId)
        .maybeSingle();
    return response != null;
  }

  Future<List<Map<String, dynamic>>> getFollowsList(
      String userId, bool isFollowers) async {
    // isFollowers true: get people following the user
    // isFollowers false: get people the user is following
    final column = isFollowers ? 'following_id' : 'follower_id';
    final targetColumn = isFollowers ? 'follower_id' : 'following_id';

    final followData = await _supabase
        .from('follows')
        .select('follower_id, following_id')
        .eq(column, userId);

    final List<String> ids =
        followData.map((f) => f[targetColumn] as String).toList();

    if (ids.isEmpty) return [];

    // Using a manual approach to avoid in_ limitations or confusion
    final List<Map<String, dynamic>> results = [];
    for (final id in ids) {
      final p =
          await _supabase.from('profiles').select().eq('id', id).maybeSingle();
      if (p != null) results.add(p);
    }

    return results;
  }
}

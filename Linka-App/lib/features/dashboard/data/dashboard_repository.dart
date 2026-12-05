import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/seller_stats.dart';
import '../../marketplace/domain/order.dart';
import '../../real_estate/domain/booking.dart';
import '../domain/withdrawal.dart';
import '../domain/ad_reward_claim.dart';
import 'package:dio/dio.dart';

final dashboardRepositoryProvider = Provider((ref) => DashboardRepository());

final sellerStatsProvider = FutureProvider<SellerStats>((ref) async {
  final repository = ref.watch(dashboardRepositoryProvider);
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) {
    return SellerStats(
      totalEarnings: 0,
      activeProducts: 0,
      activeHouses: 0,
      totalViews: 0,
      totalAdClicks: 0,
    );
  }
  return repository.getSellerStats(userId);
});

final incomingOrdersProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  return ref.read(dashboardRepositoryProvider).getIncomingOrders(userId);
});

final incomingOrdersStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return Stream.value([]);
  return ref.read(dashboardRepositoryProvider).getIncomingOrdersStream(userId);
});

final incomingBookingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  return ref.read(dashboardRepositoryProvider).getIncomingBookings(userId);
});

final incomingBookingsStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return Stream.value([]);
  return ref
      .read(dashboardRepositoryProvider)
      .getIncomingBookingsStream(userId);
});

final withdrawalsHistoryProvider =
    FutureProvider<List<Withdrawal>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];
  return ref.read(dashboardRepositoryProvider).getWithdrawalHistory(userId);
});

class DashboardRepository {
  final _supabase = Supabase.instance.client;

  String? getCurrentUserId() => _supabase.auth.currentUser?.id;

  Future<SellerStats> getSellerStats(String userId) async {
    try {
      // Fetch products count
      final productsResponse =
          await _supabase.from('products').select('*').eq('seller_id', userId);

      // Fetch houses count
      final housesResponse =
          await _supabase.from('houses').select('*').eq('owner_id', userId);

      final profileRes = await _supabase
          .from('profiles')
          .select('earnings, role, is_seller_verified')
          .eq('id', userId)
          .single();

      final isVerified = profileRes['is_seller_verified'] ?? false;
      final role = profileRes['role'] ?? 'user';
      // Filter earnings: In a real production DB we'd use a SQL query to sum orders created AFTER 'verified_at'
      // For now, we follow the user's logic that verified earnings are the 'real' ones.
      final earnings = (profileRes['earnings'] ?? 0).toDouble();

      // Check for pending/rejected applications
      final appsResponse = await _supabase
          .from('seller_applications')
          .select('status')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(1);

      final apps = appsResponse as List;
      final String? lastStatus = apps.isNotEmpty ? apps.first['status'] : null;
      final hasPending = lastStatus == 'pending';
      final hasRejected = lastStatus == 'rejected';

      // Fetch reward earnings (sum of 'approved' claims)
      final rewardsResponse = await _supabase
          .from('ad_reward_claims')
          .select('amount')
          .eq('user_id', userId)
          .eq('status', 'approved');

      final rewardEarnings = (rewardsResponse as List).fold<double>(
          0.0, (sum, item) => sum + (item['amount'] as num).toDouble());

      final products = productsResponse as List;
      final houses = housesResponse as List;

      return SellerStats(
        totalEarnings: earnings,
        rewardEarnings: rewardEarnings,
        activeProducts: products.length,
        activeHouses: houses.length,
        totalViews: 0,
        totalAdClicks: 0,
        role: role,
        isVerified: isVerified,
        hasPendingApplication: hasPending,
        hasRejectedApplication: hasRejected,
        lastApplicationStatus: lastStatus,
      );
    } catch (e) {
      return SellerStats(
        totalEarnings: 0,
        activeProducts: 0,
        activeHouses: 0,
        totalViews: 0,
        totalAdClicks: 0,
        role: 'user',
        isVerified: false,
        hasPendingApplication: false,
        hasRejectedApplication: false,
      );
    }
  }

  Future<void> applyForSeller({
    required String businessName,
    required String description,
    required String phone,
    required String specialization,
    String? ownerName,
    String? nationalId,
    String? tinNumber,
    String? businessEmail,
    String? businessLocation,
    String? businessType,
    int? yearsExperience,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase.from('seller_applications').insert({
      'user_id': userId,
      'business_name': businessName,
      'business_description': description,
      'phone': phone,
      'specialization': specialization,
      'owner_name': ownerName,
      'national_id': nationalId,
      'tin_number': tinNumber,
      'business_email': businessEmail,
      'business_location': businessLocation,
      'business_type': businessType,
      'years_experience': yearsExperience,
      'status': 'pending',
    });
  }

  Future<void> approveSeller(String userId, String applicationId,
      {String? reason}) async {
    await _supabase.from('seller_applications').update({
      'status': 'approved',
      'admin_notes': reason,
    }).eq('id', applicationId);

    await _supabase.from('profiles').update({
      'role': 'seller',
      'is_seller_verified': true,
    }).eq('id', userId);
  }

  Future<void> rejectSeller(String applicationId, {String? reason}) async {
    await _supabase.from('seller_applications').update({
      'status': 'rejected',
      'admin_notes': reason,
    }).eq('id', applicationId);
  }

  Future<List<Map<String, dynamic>>> getPendingApplications() async {
    final response = await _supabase
        .from('seller_applications')
        .select('*, profiles(username, full_name, email)')
        .eq('status', 'pending');
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> getPendingAds() async {
    final response = await _supabase
        .from('ads')
        .select('*, profiles!ads_user_id_fkey(username, full_name, email)')
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> getAllAds() async {
    final response = await _supabase
        .from('ads')
        .select('*, profiles!ads_user_id_fkey(username, full_name, email)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> getSubscriptionLogs(String userId) async {
    final response = await _supabase
        .from('subscriptions')
        .select('*')
        .eq('user_id', userId)
        .order('starts_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> approveAd(String adId, {String? reason}) async {
    await _supabase.from('ads').update({
      'status': 'active',
      'is_active': true,
      'admin_notes': reason,
    }).eq('id', adId);
  }

  Future<void> subscribeSeller(String userId, String planType) async {
    await _supabase.from('profiles').update({
      'is_seller_verified': true,
    }).eq('id', userId);

    await _supabase.from('subscriptions').insert({
      'user_id': userId,
      'plan_type': planType,
      'status': 'active',
      'starts_at': DateTime.now().toUtc().toIso8601String(),
      'expires_at': DateTime.now()
          .toUtc()
          .add(const Duration(days: 30))
          .toIso8601String(),
    });
  }

  Future<void> createAd({
    required String title,
    required String typingText,
    required List<String> mediaUrls,
    required String logoUrl,
    required String externalUrl,
    required String type,
    double budget = 0,
    bool isAdmin = false,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase.from('ads').insert({
      'user_id': userId,
      'title': title,
      'typing_text': typingText,
      'media_urls': mediaUrls,
      'logo_url': logoUrl,
      'target_url': externalUrl,
      'budget': budget,
      'image_url': mediaUrls.isNotEmpty ? mediaUrls.first : '',
      'type': type,
      'start_date': DateTime.now().toUtc().toIso8601String(),
      'end_date': DateTime.now()
          .toUtc()
          .add(const Duration(days: 30))
          .toIso8601String(),
      'status': isAdmin ? 'active' : 'pending',
      'is_active': isAdmin,
    });
  }

  Future<void> rejectAd(String adId, {String? reason}) async {
    await _supabase.from('ads').update({
      'status': 'rejected',
      'is_active': false,
      'admin_notes': reason,
    }).eq('id', adId);
  }

  Future<void> deleteAd(String adId) async {
    await _supabase.from('ads').delete().eq('id', adId);
  }

  Future<List<Map<String, dynamic>>> getActiveAds() async {
    final response = await _supabase
        .from('ads')
        .select('*')
        .eq('status', 'active')
        .eq('is_active', true);

    final List<Map<String, dynamic>> ads =
        List<Map<String, dynamic>>.from(response);
    ads.shuffle(); // Randomize
    return ads;
  }

  Future<void> createOrder(Order order) async {
    await _supabase.from('orders').insert(order.toJson());
  }

  Future<void> createBooking(Booking booking) async {
    await _supabase.from('bookings').insert(booking.toJson());
  }

  Future<List<Map<String, dynamic>>> getIncomingOrders(String sellerId) async {
    final response = await _supabase
        .from('orders')
        .select(
            '*, products(name, price, images), profiles!orders_buyer_id_fkey(username, full_name, profile_image)')
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> getIncomingBookings(String ownerId) async {
    final response = await _supabase
        .from('bookings')
        .select(
            '*, houses(title, price), profiles!bookings_user_id_fkey(username, full_name, profile_image)')
        .eq('owner_id', ownerId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Stream<List<Map<String, dynamic>>> getIncomingOrdersStream(String sellerId) {
    return _supabase
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false)
        .asyncMap((event) async {
          final response = await _supabase
              .from('orders')
              .select(
                  '*, products(name, price, images), profiles!orders_buyer_id_fkey(username, full_name, profile_image)')
              .eq('seller_id', sellerId)
              .order('created_at', ascending: false);
          return List<Map<String, dynamic>>.from(response);
        })
        .handleError((e) {
          return <Map<String, dynamic>>[];
        });
  }

  Stream<List<Map<String, dynamic>>> getIncomingBookingsStream(String ownerId) {
    return _supabase
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('owner_id', ownerId)
        .order('created_at', ascending: false)
        .asyncMap((event) async {
          final response = await _supabase
              .from('bookings')
              .select(
                  '*, houses(title, price), profiles!bookings_user_id_fkey(username, full_name, profile_image)')
              .eq('owner_id', ownerId)
              .order('created_at', ascending: false);
          return List<Map<String, dynamic>>.from(response);
        })
        .handleError((e) {
          return <Map<String, dynamic>>[];
        });
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    // 1. Get current status to avoid double crediting
    final existing = await _supabase
        .from('orders')
        .select(
            'status, seller_id, product_id, quantity, products(price, stock_quantity)')
        .eq('id', orderId)
        .single();
    if (existing['status'] == 'completed') return;

    // 2. Update status
    await _supabase.from('orders').update({'status': status}).eq('id', orderId);

    // 3. If completed, credit seller and update inventory
    if (status == 'completed') {
      final sellerId = existing['seller_id'];
      final productId = existing['product_id'];
      final orderQty = existing['quantity'] ?? 1;
      final price = (existing['products']['price'] ?? 0).toDouble();

      // Credit Seller
      if (price > 0 && sellerId != null) {
        final profile = await _supabase
            .from('profiles')
            .select('earnings')
            .eq('id', sellerId)
            .single();
        final currentEarnings = (profile['earnings'] ?? 0).toDouble();
        await _supabase.from('profiles').update({
          'earnings': currentEarnings + (price * orderQty),
        }).eq('id', sellerId);
      }

      // Update Inventory
      if (productId != null) {
        final currentStock = existing['products']['stock_quantity'] ?? 0;
        final newStock = currentStock - orderQty;
        await _supabase.from('products').update({
          'stock_quantity': newStock < 0 ? 0 : newStock,
        }).eq('id', productId);
      }
    }
  }

  Future<void> updateBookingStatus(String bookingId, String status) async {
    await _supabase
        .from('bookings')
        .update({'status': status}).eq('id', bookingId);
  }

  Future<void> clearUserActivity(String userId) async {
    await _supabase.from('orders').delete().eq('buyer_id', userId);
    await _supabase.from('bookings').delete().eq('user_id', userId);
    await _supabase.from('ad_reward_claims').delete().eq('user_id', userId).neq(
        'status',
        'approved'); // Don't delete money! Only pending/rejected/paid.
    await _supabase
        .from('call_logs')
        .delete()
        .or('caller_id.eq.$userId,receiver_id.eq.$userId');
  }

  Future<void> deleteIncomingOrder(String orderId) async {
    await _supabase.from('orders').delete().eq('id', orderId);
  }

  Future<void> deleteIncomingBooking(String bookingId) async {
    await _supabase.from('bookings').delete().eq('id', bookingId);
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final response = await _supabase
        .from('orders')
        .select(
            '*, products(name, price), profiles!orders_buyer_id_fkey(username, full_name, profile_image), seller:profiles!orders_seller_id_fkey(username)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> getAllBookings() async {
    final response = await _supabase
        .from('bookings')
        .select(
            '*, houses(title, price), profiles!bookings_user_id_fkey(username, full_name, profile_image), owner:profiles!bookings_owner_id_fkey(username)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> requestWithdrawal({
    required double amount,
    required String method,
    required String phone,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw 'User not authenticated';

    // 1. Fetch current earnings to verify funds
    final profileRes = await _supabase
        .from('profiles')
        .select('earnings')
        .eq('id', userId)
        .single();

    final currentEarnings = (profileRes['earnings'] ?? 0).toDouble();

    if (amount < 500) {
      throw 'Minimum withdrawal amount is 500 RWF';
    }

    if (currentEarnings < amount) {
      throw 'Insufficient earnings to withdraw ${amount.toInt()} RWF';
    }

    // 2. Insert withdrawal request
    await _supabase.from('withdrawals').insert({
      'user_id': userId,
      'amount': amount,
      'method': method,
      'phone': phone,
      'status': 'pending',
    });

    // 3. Deduct from earnings immediately (Atomic subtraction is better but this works for now)
    await _supabase.from('profiles').update({
      'earnings': currentEarnings - amount,
    }).eq('id', userId);
  }

  Future<List<Withdrawal>> getWithdrawalHistory(String userId) async {
    final response = await _supabase
        .from('withdrawals')
        .select('*')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return (response as List).map((json) => Withdrawal.fromJson(json)).toList();
  }

  // --- Ad Reward Claims (New Feature) ---

  Future<String> getPublicIP() async {
    try {
      final response = await Dio().get('https://api.ipify.org');
      return response.data.toString();
    } catch (_) {
      return 'Unknown';
    }
  }

  Future<int> getDailyClaimCount(String adId) async {
    final today = DateTime.now().toUtc().toIso8601String().split('T').first;
    final response = await _supabase
        .from('ad_reward_claims')
        .select('id')
        .eq('ad_id', adId)
        .gte('created_at', '${today}T00:00:00')
        .lte('created_at', '${today}T23:59:59');

    return (response as List).length;
  }

  Future<bool> hasAlreadyClaimed(String userId, String adId) async {
    final response = await _supabase
        .from('ad_reward_claims')
        .select('id')
        .eq('user_id', userId)
        .eq('ad_id', adId)
        .maybeSingle();
    return response != null;
  }

  Future<void> submitRewardClaim({
    required String adId,
    String? screenshotUrl,
  }) async {
    final userId = getCurrentUserId();
    if (userId == null) throw 'User not authenticated';

    // 1. Check if already claimed
    if (await hasAlreadyClaimed(userId, adId)) {
      throw 'You have already submitted a claim for this ad.';
    }

    // 2. Check daily limit (100 per day)
    final count = await getDailyClaimCount(adId);
    if (count >= 100) {
      throw 'Today\'s limit for this ad has been reached. Please try another ad.';
    }

    // 3. Get IP Address
    final ip = await getPublicIP();

    // 4. Fetch ad budget to calculate reward (0.01%)
    final adRes =
        await _supabase.from('ads').select('budget').eq('id', adId).single();
    final double budget = (adRes['budget'] ?? 0).toDouble();
    final double reward = budget * 0.0001; // 0.01%

    // 5. Insert claim
    await _supabase.from('ad_reward_claims').insert({
      'user_id': userId,
      'ad_id': adId,
      'screenshot_url': screenshotUrl ?? 'system_verified',
      'status': 'pending',
      'amount': reward,
      'ip_address': ip,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // --- Admin Methods for Rewards ---

  Future<List<AdRewardClaim>> getPendingRewardClaims() async {
    final response = await _supabase
        .from('ad_reward_claims')
        .select('*, profiles(username), ads(title)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);

    return (response as List)
        .map((json) => AdRewardClaim.fromJson(json))
        .toList();
  }

  Future<void> verifyRewardClaim(String claimId,
      {bool approve = true, String? reason}) async {
    final status = approve ? 'approved' : 'rejected';

    // 1. Update claim status
    final updateData = {
      'status': status,
      'verified_at': DateTime.now().toUtc().toIso8601String(),
      'admin_notes': reason,
    };

    await _supabase
        .from('ad_reward_claims')
        .update(updateData)
        .eq('id', claimId);

    // Note: The crediting of user's earnings is now handled by the
    // PostgreSQL trigger 'on_reward_claim_status_changed' in Linka.sql
    // for better atomicity.
  }

  Future<List<Map<String, dynamic>>> getPendingWithdrawals() async {
    final response = await _supabase
        .from('withdrawals')
        .select('*, profiles(username, full_name, email)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> updateWithdrawalStatus(String id, String status) async {
    await _supabase.from('withdrawals').update({'status': status}).eq('id', id);
  }

  // --- Reward Withdrawal Methods ---

  /// Get only approved (withdrawable) rewards for the current user
  Future<List<Map<String, dynamic>>> getUserApprovedRewards(
      String userId) async {
    final response = await _supabase
        .from('ad_reward_claims')
        .select('*, ads(title)')
        .eq('user_id', userId)
        .eq('status', 'approved')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  /// Check how many reward withdrawals the user has made today
  Future<int> getTodayRewardWithdrawalCount(String userId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final response = await _supabase
        .from('withdrawals')
        .select('id')
        .eq('user_id', userId)
        .eq('source', 'rewards')
        .gte('created_at', '${today}T00:00:00')
        .lte('created_at', '${today}T23:59:59');
    return (response as List).length;
  }

  /// Request withdrawal from approved rewards (1000 FRW min, 2/day max)
  Future<void> requestRewardWithdrawal({
    required List<String> claimIds,
    required double totalAmount,
    required String method,
    required String phone,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw 'User not authenticated';

    // 1. Enforce minimum threshold
    if (totalAmount < 1000) {
      throw 'Minimum withdrawal amount is 1,000 FRW. Select more rewards.';
    }

    // 2. Enforce 2 withdrawals per day limit
    final todayCount = await getTodayRewardWithdrawalCount(userId);
    if (todayCount >= 2) {
      throw 'You can only withdraw rewards 2 times per day. Please try again tomorrow.';
    }

    // 3. Insert withdrawal request with source = 'rewards'
    await _supabase.from('withdrawals').insert({
      'user_id': userId,
      'amount': totalAmount,
      'method': method,
      'phone': phone,
      'status': 'pending',
      'source': 'rewards',
      'claim_ids': claimIds,
    });

    // 4. Mark selected reward claims as 'withdrawn' (pending admin payment)
    for (final claimId in claimIds) {
      await _supabase
          .from('ad_reward_claims')
          .update({'status': 'withdrawn'}).eq('id', claimId);
    }
  }

  /// Admin marks withdrawal as paid — removes rewards from user's activity
  Future<void> markWithdrawalAsPaid(String withdrawalId) async {
    // We only need to update the status here.
    // The Postgres trigger 'on_withdrawal_status_changed' handles updating
    // the status of associated 'ad_reward_claims' to 'paid' automatically.
    await _supabase
        .from('withdrawals')
        .update({'status': 'paid'}).eq('id', withdrawalId);
  }

  // --- Announcements ---

  Future<List<Map<String, dynamic>>> getAllAnnouncements() async {
    final response = await _supabase
        .from('announcements')
        .select('*')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> deleteAnnouncement(String id) async {
    await _supabase.from('announcements').delete().eq('id', id);
  }
}

final allAnnouncementsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getAllAnnouncements();
});


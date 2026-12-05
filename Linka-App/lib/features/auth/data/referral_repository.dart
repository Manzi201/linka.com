// ignore_for_file: avoid_print
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final referralRepositoryProvider = Provider((ref) => ReferralRepository());

class ReferralRepository {
  final _supabase = Supabase.instance.client;

  String getReferralCode() {
    final user = _supabase.auth.currentUser;
    if (user == null) return '';
    // Use part of UID as referral code
    return user.id.substring(0, 8).toUpperCase();
  }

  Future<int> getReferralCount() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return 0;

      final response = await _supabase
          .from('profiles')
          .select('referral_count')
          .eq('id', user.id)
          .single();

      return response['referral_count'] as int? ?? 0;
    } catch (e) {
      return 0;
    }
  }

  Future<void> processReferral(String code) async {
    // Logic to reward the referrer
    // In a real app, this would be an edge function or a secure RPC call
    print('Processing referral for code: $code');
  }
}


import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/dashboard_repository.dart';

class RewardClaimScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> ad;
  final bool verifiedByWatch;
  const RewardClaimScreen(
      {super.key, required this.ad, this.verifiedByWatch = false});

  @override
  ConsumerState<RewardClaimScreen> createState() => _RewardClaimScreenState();
}

class _RewardClaimScreenState extends ConsumerState<RewardClaimScreen> {
  bool _isUploading = false;

  Future<void> _submitClaim() async {
    if (widget.ad['type'] == 'video' && !widget.verifiedByWatch) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please watch the ad to the end first.')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) throw 'User not authenticated';

      // Block verified sellers
      final profile = await supabase
          .from('profiles')
          .select('is_seller_verified, role')
          .eq('id', userId)
          .single();
      final isVerifiedSeller =
          profile['is_seller_verified'] == true || profile['role'] == 'seller';
      if (isVerifiedSeller) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your account is seller verified.'),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
            ),
          );
          setState(() => _isUploading = false);
        }
        return;
      }

      // Submit claim to database
      await ref.read(dashboardRepositoryProvider).submitRewardClaim(
            adId: widget.ad['id'],
            screenshotUrl:
                widget.verifiedByWatch ? 'system_verified' : 'proof_manual',
          );

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Claim Submitted'),
            content: const Text(
                'Your proof has been submitted successfully. Verification will be completed within 24 hours.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context); // Pop dialog
                  Navigator.pop(context); // Pop screen
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final budget = (widget.ad['budget'] ?? 0).toDouble();
    final reward = budget * 0.0001;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Claim Reward'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.blue.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white12
                      : Colors.blue.withValues(alpha: 0.1),
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.wallet_giftcard_rounded,
                      size: 48, color: Colors.amber),
                  const SizedBox(height: 12),
                  const Text(
                    'Ad Reward Potential',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${reward.toStringAsFixed(2)} RWF',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.amber,
                    ),
                  ),
                  Text(
                    '(0.01% of ad budget)',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.textTheme.bodySmall?.color
                          ?.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'Verification Status',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your viewing progress has been tracked by our system. Once confirmed, your account will be credited after admin review.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: widget.verifiedByWatch
                    ? Colors.green.withValues(alpha: 0.1)
                    : Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: widget.verifiedByWatch ? Colors.green : Colors.amber,
                    width: 2),
              ),
              child: Column(
                children: [
                  Icon(
                    widget.verifiedByWatch
                        ? Icons.check_circle_rounded
                        : Icons.pending_rounded,
                    size: 60,
                    color: widget.verifiedByWatch ? Colors.green : Colors.amber,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.verifiedByWatch
                        ? 'VIEWING VERIFIED'
                        : 'PENDING VERIFICATION',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color:
                          widget.verifiedByWatch ? Colors.green : Colors.amber,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.verifiedByWatch
                        ? 'You have watched the video until the end.'
                        : 'Please watch the ad to the end to verify.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: widget.verifiedByWatch
                          ? Colors.green[800]
                          : Colors.amber[800],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            const Text(
              'Terms & Conditions:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _buildRule('Only 1 claim allowed per ad'),
            _buildRule('Verification takes up to 24 hours'),
            _buildRule('Limit: First 100 viewers per day'),
            _buildRule('Fraud detection (IP tracking) active'),
            const SizedBox(height: 48),
            const SizedBox(height: 48),
            if (widget.ad['type'] == 'video')
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _submitClaim,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isUploading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Confirm & Submit Proof',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: Colors.orange.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: Colors.orange),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Rewards are currently available for video ads only.',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRule(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, size: 16, color: Colors.green),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 13, color: Colors.grey))),
        ],
      ),
    );
  }
}


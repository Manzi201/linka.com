import 'package:flutter/material.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'ad_creation_screen.dart';
import 'admin_dashboard_screen.dart';
import '../../data/dashboard_repository.dart';
import '../../domain/seller_stats.dart';
import 'seller_application_screen.dart';
import 'my_activity_screen.dart';
import '../../../marketplace/presentation/screens/seller_listings_screen.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:linka_app/shared/widgets/linka_error_widget.dart';

class SellerDashboardScreen extends ConsumerWidget {
  const SellerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Force a fresh fetch if needed
    final statsAsync = ref.watch(sellerStatsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: const LinkaBackButton(),
        title: Text('My Dashboard',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w900,
                fontSize: 18,
                letterSpacing: -0.5)),
        centerTitle: true,
      ),
      body: statsAsync.when(
        data: (stats) {
          if (stats.role == 'admin') {
            return _buildAdminRedirect(context);
          }
          if (stats.role != 'seller' || !stats.isVerified) {
            return _buildApplyUI(context, ref, stats);
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              return _buildDashboard(context, ref, stats, constraints);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => LinkaErrorWidget(
          errorMessage: err.toString(),
          onRetry: () => ref.invalidate(sellerStatsProvider),
        ),
      ),
    );
  }

  Widget _buildDashboard(BuildContext context, WidgetRef ref, SellerStats stats,
      BoxConstraints constraints) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Business Overview',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.onSurface,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 20),
          _buildEarningCard(context, ref, stats),
          const SizedBox(height: 32),
          _buildStatsGrid(context, stats),
          const SizedBox(height: 32),
          Text(
            'Quick Management',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.onSurface,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 16),
          _buildActionGrid(context),
          const SizedBox(height: 32),
          _buildIncomingActivity(context, ref),
          const SizedBox(height: 32),
          _buildVerificationStatus(context, stats),
          const SizedBox(height: 32),
          _buildSubscriptionHistory(context, ref),
        ],
      ),
    );
  }

  Widget _buildSubscriptionHistory(BuildContext context, WidgetRef ref) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Subscription History',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          future:
              ref.read(dashboardRepositoryProvider).getSubscriptionLogs(userId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('No subscription history found.'),
              );
            }

            final logs = snapshot.data!;
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: logs.length > 5 ? 5 : logs.length,
              itemBuilder: (context, index) {
                final log = logs[index];
                final date = DateTime.parse(log['starts_at']);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            log['plan_type'] ?? 'Unknown Plan',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            DateFormat('MMM dd, yyyy').format(date),
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: log['status'] == 'active'
                              ? Colors.green.withValues(alpha: 0.1)
                              : Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          log['status']?.toUpperCase() ?? 'INACTIVE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: log['status'] == 'active'
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildVerificationStatus(BuildContext context, SellerStats stats) {
    final isVerified = stats.isVerified;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isVerified
            ? const Color(0xFF10B981).withValues(alpha: 0.1)
            : const Color(0xFFF59E0B).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isVerified
              ? const Color(0xFF10B981).withValues(alpha: 0.3)
              : const Color(0xFFF59E0B).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isVerified
                    ? Icons.verified_rounded
                    : Icons.warning_amber_rounded,
                color: isVerified
                    ? const Color(0xFF10B981)
                    : const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 12),
              Text(
                isVerified ? 'Verified Seller' : 'Verification Required',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: isVerified
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isVerified
                ? 'Your account is verified. You can post unlimited products and houses.'
                : 'Subscribe to become a verified seller and unlock posting features.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.7),
              fontWeight: FontWeight.w500,
            ),
          ),
          if (!isVerified) ...[
            const SizedBox(height: 20),
            Consumer(builder: (context, ref, _) {
              return ElevatedButton(
                onPressed: () async {
                  // In a real app, this would trigger a payment gateway
                  await ref.read(dashboardRepositoryProvider).subscribeSeller(
                        Supabase.instance.client.auth.currentUser!.id,
                        'Monthly Premium',
                      );
                  ref.invalidate(sellerStatsProvider);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text('Subscribe Now (5,000 RWF/mo)',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildEarningCard(
      BuildContext context, WidgetRef ref, SellerStats stats) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0052D4), Color(0xFF4364F7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0052D4).withValues(alpha: 0.4),
            blurRadius: 25,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Icon(Icons.account_balance_wallet,
                size: 120, color: Colors.white.withValues(alpha: 0.1)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total Revenue',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              Text(
                '${NumberFormat('#,###').format(stats.combinedEarnings)} RWF',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.5,
                ),
              ),
              if (stats.rewardEarnings > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wallet_giftcard_rounded,
                          color: Colors.amber, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        'Ad Rewards: ${NumberFormat('#,###').format(stats.rewardEarnings)} RWF',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _showWithdrawDialog(
                          context, ref, stats.totalEarnings),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0052D4),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('Withdraw Funds',
                          style: TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.history, color: Colors.white),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MyActivityScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context, SellerStats stats) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 2;
        double childAspectRatio = 1.3;

        if (width > 900) {
          crossAxisCount = 4; // Use 4 for wider screens
          childAspectRatio = 1.8;
        } else if (width > 600) {
          crossAxisCount = 3;
          childAspectRatio = 1.6;
        }

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          childAspectRatio: childAspectRatio,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildStatItem(
                context,
                'Active Ads',
                stats.activeProducts.toString(),
                Icons.campaign_rounded,
                const Color(0xFF6366F1)),
            _buildStatItem(context, 'Impressions', stats.totalViews.toString(),
                Icons.remove_red_eye_rounded, const Color(0xFF3B82F6)),
          ],
        );
      },
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value,
      IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.1), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 2;
        double childAspectRatio = 2.3;

        if (width > 900) {
          crossAxisCount = 4;
          childAspectRatio = 2.8;
        } else if (width > 600) {
          crossAxisCount = 3;
          childAspectRatio = 2.5;
        }

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          childAspectRatio: childAspectRatio,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildActionItem(context, 'Post Ad', Icons.campaign_rounded,
                const Color(0xFFF59E0B), onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AdCreationScreen(),
                ),
              );
            }),
            _buildActionItem(context, 'Listings', Icons.inventory_2_outlined,
                const Color(0xFF0052D4), onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SellerListingsScreen(),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildActionItem(
      BuildContext context, String label, IconData icon, Color color,
      {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap ?? () {},
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildAdminRedirect(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withValues(alpha: 0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                size: 64,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 40),
            Text(
              'Admin Access Detected',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You are logged in with administrative privileges. Proceed to the Management Console to oversee operations.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      theme.colorScheme.primary.withValues(alpha: 0.8),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AdminDashboardScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    'Open Admin Console',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApplyUI(BuildContext context, WidgetRef ref, SellerStats stats) {
    final theme = Theme.of(context);
    bool isSubRequired = stats.role == 'seller' && !stats.isVerified;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildEarningCard(context, ref, stats),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSubRequired
                  ? Icons.verified_user_rounded
                  : Icons.storefront_rounded,
              size: 80,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 40),
          Text(
            isSubRequired
                ? 'Subscription Required'
                : (stats.hasPendingApplication
                    ? 'Application Pending'
                    : 'Become a Seller'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: theme.colorScheme.onSurface,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isSubRequired
                ? 'Your application was approved! Activate your seller account to start posting.'
                : (stats.hasPendingApplication
                    ? 'Your application is currently being reviewed. We will notify you once it\'s approved.'
                    : 'Build your business on Linka. Start selling products and houses to our community.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 56),
          if (!stats.hasPendingApplication && !isSubRequired)
            SizedBox(
              width: double.infinity,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      const Color(0xFF6366F1)
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SellerApplicationScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    'Apply for Seller',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          if (isSubRequired)
            SizedBox(
              width: double.infinity,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFF97316)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () => _showSubscriptionPicker(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    'Pay Subscription',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          if (stats.hasPendingApplication)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_rounded, color: Colors.amber, size: 20),
                  SizedBox(width: 12),
                  Text(
                    'Verification in progress',
                    style: TextStyle(
                      color: Colors.amber,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showSubscriptionPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return Consumer(builder: (context, ref, child) {
          return Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Choose Plan',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                _buildPlanItem(context, ref, 'Monthly', '10,000 RWF / month'),
                const SizedBox(height: 16),
                _buildPlanItem(context, ref, 'Yearly', '100,000 RWF / year'),
                const SizedBox(height: 32),
              ],
            ),
          );
        });
      },
    );
  }

  Widget _buildPlanItem(
      BuildContext context, WidgetRef ref, String title, String price) {
    return InkWell(
      onTap: () async {
        final userId = ref.read(dashboardRepositoryProvider).getCurrentUserId();
        if (userId != null) {
          await ref
              .read(dashboardRepositoryProvider)
              .subscribeSeller(userId, title);
          if (context.mounted) {
            Navigator.pop(context);
            // Refresh stats
            ref.invalidate(sellerStatsProvider);
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18)),
                Text(price, style: const TextStyle(color: Colors.grey)),
              ],
            ),
            const Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingActivity(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Incoming Activity',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -0.8,
              ),
            ),
            TextButton(
              onPressed: () {
                ref.invalidate(incomingOrdersProvider);
                ref.invalidate(incomingBookingsProvider);
              },
              child: const Text('Refresh',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DefaultTabController(
          length: 2,
          child: Column(
            children: [
              TabBar(
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                labelColor: Theme.of(context).colorScheme.primary,
                unselectedLabelColor: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.5),
                indicatorSize: TabBarIndicatorSize.label,
                indicatorWeight: 3,
                tabs: const [
                  Tab(text: 'Orders'),
                  Tab(text: 'Bookings'),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 400,
                child: TabBarView(
                  children: [
                    _buildOrdersList(context, ref),
                    _buildBookingsList(context, ref),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersList(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(incomingOrdersStreamProvider);
    final theme = Theme.of(context);
    return ordersAsync.when(
      data: (orders) {
        if (orders.isEmpty) return _buildEmptyState(context, 'No orders yet');
        return ListView.builder(
          itemCount: orders.length,
          itemBuilder: (context, index) =>
              _buildOrderItem(context, ref, orders[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 40, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            const Text('Failed to load orders',
                style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(incomingOrdersStreamProvider),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsList(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(incomingBookingsStreamProvider);
    final theme = Theme.of(context);
    return bookingsAsync.when(
      data: (bookings) {
        if (bookings.isEmpty) {
          return _buildEmptyState(context, 'No bookings yet');
        }
        return ListView.builder(
          itemCount: bookings.length,
          itemBuilder: (context, index) =>
              _buildBookingItem(context, ref, bookings[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 40, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            const Text('Failed to load bookings',
                style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(incomingBookingsStreamProvider),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderItem(
      BuildContext context, WidgetRef ref, Map<String, dynamic> order) {
    final buyer = order['profiles'];
    final product = order['products'];
    final status = order['status'] ?? 'pending';
    final date = DateTime.parse(order['created_at']);
    final quantity = order['quantity'] ?? 1;

    // Determine the product image: prefer the selected_image, fallback to first product image
    final String? selectedImage = order['selected_image'];
    final List<dynamic> productImages =
        (product?['images'] as List<dynamic>?) ?? [];
    final String? displayImage =
        selectedImage ?? (productImages.isNotEmpty ? productImages.first : null);

    return GestureDetector(
      onTap: () => _showOrderDetails(context, ref, order),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color:
              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Product image thumbnail
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.08),
                    image: displayImage != null
                        ? DecorationImage(
                            image: NetworkImage(displayImage),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: displayImage == null
                      ? Icon(Icons.inventory_2_outlined,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.3),
                          size: 24)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product?['name'] ?? 'Product',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundImage: buyer?['profile_image'] != null
                                ? NetworkImage(buyer!['profile_image'])
                                : null,
                            child: buyer?['profile_image'] == null
                                ? const Icon(Icons.person, size: 12)
                                : null,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(buyer?['username'] ?? 'Anonymous',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.6)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildStatusBadge(status),
                    const SizedBox(height: 6),
                    if (quantity > 1)
                      Text('x$quantity',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(context).colorScheme.primary)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.phone_outlined, size: 14),
                const SizedBox(width: 4),
                Text(order['buyer_phone'] ?? 'N/A',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text(DateFormat('MMM dd, HH:mm').format(date),
                    style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.4))),
              ],
            ),
            if (order['buyer_address'] != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                      child: Text(order['buyer_address'],
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (order['buyer_location_lat'] != null)
                  IconButton.filledTonal(
                    onPressed: () => _openMap(
                        order['buyer_location_lat'],
                        order['buyer_location_lng']),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    tooltip: 'View on Map',
                  ),
                const SizedBox(width: 8),
                if (status == 'pending')
                  ElevatedButton(
                    onPressed: () => _updateOrderStatus(
                        context, ref, order['id'], 'completed'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Complete Order',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                if (status == 'completed' || status == 'cancelled')
                  IconButton(
                    onPressed: () => _deleteOrder(context, ref, order['id']),
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red, size: 20),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingItem(
      BuildContext context, WidgetRef ref, Map<String, dynamic> booking) {
    final user = booking['profiles'];
    final house = booking['houses'];
    final status = booking['status'] ?? 'pending';
    final date = DateTime.parse(booking['created_at']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundImage: user?['profile_image'] != null
                    ? NetworkImage(user!['profile_image'])
                    : null,
                child: user?['profile_image'] == null
                    ? const Icon(Icons.person)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?['username'] ?? 'Anonymous',
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text(house?['title'] ?? 'House',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6))),
                  ],
                ),
              ),
              _buildStatusBadge(status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.phone_outlined, size: 14),
              const SizedBox(width: 4),
              Text(booking['user_phone'] ?? 'N/A',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text(DateFormat('MMM dd, HH:mm').format(date),
                  style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.4))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (booking['user_location_lat'] != null)
                IconButton.filledTonal(
                  onPressed: () => _openMap(booking['user_location_lat'],
                      booking['user_location_lng']),
                  icon: const Icon(Icons.map_outlined, size: 18),
                ),
              const SizedBox(width: 8),
              if (status == 'pending')
                ElevatedButton(
                  onPressed: () => _updateBookingStatus(
                      context, ref, booking['id'], 'confirmed'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: const Text('Confirm Visit',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              if (status == 'confirmed' || status == 'cancelled')
                IconButton(
                  onPressed: () => _deleteBooking(context, ref, booking['id']),
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.red, size: 20),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color = Colors.orange;
    if (status == 'completed' || status == 'confirmed') color = Colors.green;
    if (status == 'cancelled') color = Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        status.toUpperCase(),
        style:
            TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Text(message,
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.4))),
        ],
      ),
    );
  }
  void _showOrderDetails(
      BuildContext context, WidgetRef ref, Map<String, dynamic> order) {
    final buyer = order['profiles'];
    final product = order['products'];
    final status = order['status'] ?? 'pending';
    final date = DateTime.parse(order['created_at']);
    final quantity = order['quantity'] ?? 1;
    final price = (product?['price'] ?? 0).toDouble();
    final totalPrice = price * quantity;

    final String? selectedImage = order['selected_image'];
    final List<dynamic> productImages =
        (product?['images'] as List<dynamic>?) ?? [];
    final String? displayImage =
        selectedImage ?? (productImages.isNotEmpty ? productImages.first : null);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product Image
                    if (displayImage != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.network(
                          displayImage,
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 220,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Center(
                              child: Icon(Icons.broken_image_outlined,
                                  size: 48, color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                    if (displayImage == null)
                      Container(
                        height: 140,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(Icons.inventory_2_outlined,
                            size: 48,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.2)),
                      ),
                    const SizedBox(height: 20),
                    // Product name & status
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product?['name'] ?? 'Product',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        _buildStatusBadge(status),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Price & Quantity row
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Unit Price',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                      fontWeight: FontWeight.w600)),
                              Text(
                                  '${NumberFormat('#,###').format(price)} RWF',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900)),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            width: 1,
                            height: 36,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.1),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Qty',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                      fontWeight: FontWeight.w600)),
                              Text('x$quantity',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900)),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            width: 1,
                            height: 36,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.1),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Total',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                      fontWeight: FontWeight.w600)),
                              Text(
                                  '${NumberFormat('#,###').format(totalPrice)} RWF',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: theme.colorScheme.primary)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Buyer Info Section
                    Text('Buyer Details',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.5))),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundImage:
                                    buyer?['profile_image'] != null
                                        ? NetworkImage(
                                            buyer!['profile_image'])
                                        : null,
                                child: buyer?['profile_image'] == null
                                    ? const Icon(Icons.person)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    buyer?['username'] ?? 'Anonymous',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15),
                                  ),
                                  if (buyer?['full_name'] != null)
                                    Text(
                                      buyer!['full_name'],
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: theme
                                              .colorScheme.onSurface
                                              .withValues(alpha: 0.5)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _detailRow(Icons.phone_outlined,
                              order['buyer_phone'] ?? 'N/A', theme),
                          if (order['buyer_address'] != null) ...[
                            const SizedBox(height: 10),
                            _detailRow(Icons.location_on_outlined,
                                order['buyer_address'], theme),
                          ],
                          const SizedBox(height: 10),
                          _detailRow(
                              Icons.calendar_today_outlined,
                              DateFormat('EEEE, MMM dd yyyy · HH:mm')
                                  .format(date),
                              theme),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Action buttons
                    Row(
                      children: [
                        if (order['buyer_location_lat'] != null)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _openMap(order['buyer_location_lat'],
                                    order['buyer_location_lng']);
                              },
                              icon:
                                  const Icon(Icons.map_outlined, size: 18),
                              label: const Text('View Map',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800)),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        if (order['buyer_location_lat'] != null &&
                            status == 'pending')
                          const SizedBox(width: 12),
                        if (status == 'pending')
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _updateOrderStatus(context, ref,
                                    order['id'], 'completed');
                              },
                              icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 18),
                              label: const Text('Complete',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        if (status == 'completed' ||
                            status == 'cancelled')
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _deleteOrder(
                                    context, ref, order['id']);
                              },
                              icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18),
                              label: const Text('Delete',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text, ThemeData theme) {
    return Row(
      children: [
        Icon(icon,
            size: 16,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: 0.7))),
        ),
      ],
    );
  }

  Future<void> _openMap(double lat, double lng) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  Future<void> _updateOrderStatus(
      BuildContext context, WidgetRef ref, String id, String status) async {
    try {
      await ref.read(dashboardRepositoryProvider).updateOrderStatus(id, status);
      ref.invalidate(incomingOrdersStreamProvider);
      ref.invalidate(sellerStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Order marked as $status!'),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error updating order: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _updateBookingStatus(
      BuildContext context, WidgetRef ref, String id, String status) async {
    try {
      await ref
          .read(dashboardRepositoryProvider)
          .updateBookingStatus(id, status);
      ref.invalidate(incomingBookingsStreamProvider);
      ref.invalidate(sellerStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Booking $status!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error updating booking: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteOrder(
      BuildContext context, WidgetRef ref, String id) async {
    try {
      await ref.read(dashboardRepositoryProvider).deleteIncomingOrder(id);
      ref.invalidate(incomingOrdersStreamProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Order deleted')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _deleteBooking(
      BuildContext context, WidgetRef ref, String id) async {
    try {
      await ref.read(dashboardRepositoryProvider).deleteIncomingBooking(id);
      ref.invalidate(incomingBookingsStreamProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Booking deleted')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  void _showWithdrawDialog(
      BuildContext context, WidgetRef ref, double totalEarnings) {
    final amountController = TextEditingController();
    final phoneController = TextEditingController();
    String selectedMethod = 'momo';
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 32,
            left: 24,
            right: 24,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Withdraw Funds',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1),
                ),
                const SizedBox(height: 8),
                Text(
                  'Available: ${NumberFormat('#,###').format(totalEarnings)} RWF',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Choose Channel',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildMethodOption(
                        'momo', 'MTN Momo', Icons.phone_android, selectedMethod,
                        (val) {
                      setState(() => selectedMethod = val);
                    }),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Amount (RWF)',
                    hintText: 'Minimum 500 RWF',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                    prefixIcon: const Icon(Icons.money),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Phone Number',
                    hintText: 'e.g. 078XXXXXXX',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                    prefixIcon: const Icon(Icons.phone),
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () async {
                            if (amountController.text.isEmpty ||
                                phoneController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Please fill all fields')),
                              );
                              return;
                            }

                            final amount =
                                double.tryParse(amountController.text);
                            if (amount == null || amount < 500) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Invalid amount (min 500 RWF)')),
                              );
                              return;
                            }

                            if (amount > totalEarnings) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Insufficient funds')),
                              );
                              return;
                            }

                            setState(() => isLoading = true);
                            try {
                              await ref
                                  .read(dashboardRepositoryProvider)
                                  .requestWithdrawal(
                                    amount: amount,
                                    method: selectedMethod,
                                    phone: phoneController.text,
                                  );

                              // Success! Refresh stats
                              ref.invalidate(sellerStatsProvider);
                              ref.invalidate(withdrawalsHistoryProvider);

                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Withdrawal request submitted!'),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text('Error: $e'),
                                      backgroundColor: Colors.red),
                                );
                              }
                            } finally {
                              // Check context.mounted again here or use a variable
                              setState(() => isLoading = false);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Confirm Withdrawal',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMethodOption(String value, String label, IconData icon,
      String selected, Function(String) onSelect) {
    final isSelected = value == selected;
    return Expanded(
      child: GestureDetector(
        onTap: () => onSelect(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF6366F1).withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF6366F1)
                  : Colors.grey.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: isSelected ? const Color(0xFF6366F1) : Colors.grey),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? const Color(0xFF6366F1) : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


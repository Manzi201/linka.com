import 'package:flutter/material.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/dashboard_repository.dart';
import '../../domain/ad_reward_claim.dart';
import '../../../../shared/widgets/ad_promotion_widgets.dart';
import 'announcement_creation_screen.dart';

// Providers for reactive state
final _pendingAppsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getPendingApplications();
});

final _allAdsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getAllAds();
});

final _allOrdersProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getAllOrders();
});

final _allBookingsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getAllBookings();
});

final _pendingRewardsProvider =
    FutureProvider.autoDispose<List<AdRewardClaim>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getPendingRewardClaims();
});

final _pendingWithdrawalsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(dashboardRepositoryProvider).getPendingWithdrawals();
});

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const _blue = Color(0xFF007AFF);
  static const _lightBg = Color(0xFFF8FAFC);
  static const _darkBg = Color(0xFF0A0F1E);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? _darkBg : _lightBg;
    final surfaceColor = isDark ? const Color(0xFF1E293B) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: const LinkaBackButton(),
        title: Text(
          'Admin Console',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: _StatsRow(),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: TabBar(
              controller: _tabController,
              indicatorColor: _blue,
              indicatorWeight: 4,
              indicatorSize: TabBarIndicatorSize.label,
              labelColor: _blue,
              unselectedLabelColor: Colors.grey,
              dividerColor: Colors.transparent,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(
                  icon: Icon(Icons.storefront_rounded, size: 20),
                  text: 'Sellers',
                ),
                Tab(
                  icon: Icon(Icons.campaign_rounded, size: 20),
                  text: 'Ads',
                ),
                Tab(
                  icon: Icon(Icons.wallet_giftcard_rounded, size: 20),
                  text: 'Rewards',
                ),
                Tab(
                  icon: Icon(Icons.receipt_long_rounded, size: 20),
                  text: 'Activity',
                ),
                Tab(
                  icon: Icon(Icons.account_balance_wallet_rounded, size: 20),
                  text: 'Withdrawals',
                ),
                Tab(
                  icon: Icon(Icons.notifications_active_rounded, size: 20),
                  text: 'Announcements',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _ApplicationsList(surfaceColor: surfaceColor),
                _AdsList(surfaceColor: surfaceColor),
                _RewardsList(surfaceColor: surfaceColor),
                _ActivityList(surfaceColor: surfaceColor),
                _WithdrawalsList(surfaceColor: surfaceColor),
                _AnnouncementsList(surfaceColor: surfaceColor),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AnnouncementCreationScreen()),
          );
        },
        label: const Text('Post Announcement',
            style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
        icon: const Icon(Icons.campaign_rounded, color: Colors.white),
        backgroundColor: const Color(0xFF007AFF),
      ),
    );
  }
}

class _StatsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps = ref.watch(_pendingAppsProvider);
    final appsCount = apps.maybeWhen(data: (d) => d.length, orElse: () => 0);

    final ads = ref.watch(_allAdsProvider);
    final pendingAdsCount = ads.maybeWhen(
        data: (d) => d.where((a) => a['status'] == 'pending').length,
        orElse: () => 0);

    final rewards = ref.watch(_pendingRewardsProvider);
    final rewardsCount =
        rewards.maybeWhen(data: (d) => d.length, orElse: () => 0);

    final withdrawals = ref.watch(_pendingWithdrawalsProvider);
    final withdrawalsCount =
        withdrawals.maybeWhen(data: (d) => d.length, orElse: () => 0);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _StatChip(
              label: 'Sellers',
              value: appsCount,
              color: const Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          _StatChip(
              label: 'Ads',
              value: pendingAdsCount,
              color: const Color(0xFF10B981)),
          const SizedBox(width: 8),
          _StatChip(label: 'Rewards', value: rewardsCount, color: Colors.amber),
          const SizedBox(width: 8),
          _StatChip(
              label: 'Withdrawals',
              value: withdrawalsCount,
              color: Colors.redAccent),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatChip(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              '$value $label',
              style: TextStyle(
                  color: color, fontSize: 13, fontWeight: FontWeight.w900),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── SELLERS TAB ────────────────────────────────────────────────────────────

class _ApplicationsList extends ConsumerWidget {
  final Color surfaceColor;
  const _ApplicationsList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(_pendingAppsProvider);

    return appsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Color(0xFF007AFF)),
      ),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: e.toString(),
        color: Colors.red,
      ),
      data: (apps) {
        if (apps.isEmpty) {
          return const _EmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: 'All Clear!',
            subtitle: 'No pending seller applications',
            color: Color(0xFF10B981),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_pendingAppsProvider),
          color: const Color(0xFF007AFF),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: apps.length,
            itemBuilder: (context, index) {
              final app = apps[index];
              final profile = app['profiles'] as Map<String, dynamic>? ?? {};
              return _SellerCard(
                app: app,
                profile: profile,
                ref: ref,
                surfaceColor: surfaceColor,
              );
            },
          ),
        );
      },
    );
  }
}

class _SellerCard extends StatefulWidget {
  final Map<String, dynamic> app;
  final Map<String, dynamic> profile;
  final WidgetRef ref;
  final Color surfaceColor;
  const _SellerCard({
    required this.app,
    required this.profile,
    required this.ref,
    required this.surfaceColor,
  });

  @override
  State<_SellerCard> createState() => _SellerCardState();
}

class _SellerCardState extends State<_SellerCard> {
  bool _isApproving = false;
  bool _isRejecting = false;
  bool _done = false;

  Future<void> _approve() async {
    final reason = await _showReasonDialog(
        'Approve Seller', 'Enter approval reason (optional)');
    if (reason == null) return; // User cancelled

    setState(() => _isApproving = true);
    try {
      await widget.ref.read(dashboardRepositoryProvider).approveSeller(
            widget.app['user_id'],
            widget.app['id'],
            reason: reason,
          );
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_pendingAppsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text('${widget.app['business_name']} approved!'),
            ]),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isApproving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Future<void> _reject() async {
    final reason = await _showReasonDialog(
        'Reject Seller', 'Enter rejection reason (required)',
        required: true);
    if (reason == null) return;

    setState(() => _isRejecting = true);
    try {
      await widget.ref
          .read(dashboardRepositoryProvider)
          .rejectSeller(widget.app['id'], reason: reason);
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_pendingAppsProvider);
      }
    } catch (e) {
      if (mounted) setState(() => _isRejecting = false);
    }
  }

  Future<String?> _showReasonDialog(String title, String hint,
      {bool required = false}) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final isReject = title.contains('Reject');
    final accentColor = isReject ? Colors.red : const Color(0xFF10B981);

    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;

        return Dialog(
          
          elevation: 0,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111827) : Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.1),
                  blurRadius: 40,
                  offset: const Offset(0, 20),
                )
              ],
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isReject ? Icons.close_rounded : Icons.check_rounded,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: controller,
                    maxLines: 3,
                    autofocus: true,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Enter reason here...',
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1F2937)
                          : const Color(0xFFF3F4F6),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                    validator: required
                        ? (v) => v!.isEmpty ? 'Reason is required' : null
                        : null,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          child: const Text('Cancel',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            if (formKey.currentState!.validate()) {
                              Navigator.pop(ctx, controller.text.trim());
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accentColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          child: Text(
                            isReject ? 'Reject' : 'Approve',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = widget.surfaceColor;
    final detailsBg = isDark
        ? Colors.black.withValues(alpha: 0.2)
        : Colors.grey.withValues(alpha: 0.05);
    final name =
        widget.profile['full_name'] ?? widget.profile['username'] ?? 'Unknown';
    final email = widget.profile['email'] ?? 'N/A';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.grey.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.2)
                  : Colors.grey.withValues(alpha: 0.02),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFF97316)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.storefront_rounded,
                      color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.app['business_name'] ?? 'Unknown',
                          style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('by $name',
                          style: TextStyle(
                              color: isDark
                                  ? const Color(0xFF64748B)
                                  : Colors.black45,
                              fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _InfoRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: email,
                    isDark: isDark),
                const SizedBox(height: 10),
                _InfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: widget.app['phone'] ?? 'N/A',
                    isDark: isDark),
                if (widget.app['business_description'] != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: detailsBg,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(widget.app['business_description'],
                        style: TextStyle(
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : Colors.black87,
                            fontSize: 13,
                            height: 1.5)),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _isRejecting || _isApproving ? null : _reject,
                        icon: _isRejecting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.red))
                            : const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Reject'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed:
                            _isApproving || _isRejecting ? null : _approve,
                        icon: _isApproving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_rounded, size: 16),
                        label: const Text('Approve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── ADS TAB ────────────────────────────────────────────────────────────────

class _AdsList extends ConsumerWidget {
  final Color surfaceColor;
  const _AdsList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adsAsync = ref.watch(_allAdsProvider);

    return adsAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF007AFF))),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: e.toString(),
        color: Colors.red,
      ),
      data: (ads) {
        if (ads.isEmpty) {
          return const _EmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: 'All Clear!',
            subtitle: 'No pending advertisements',
            color: Color(0xFF10B981),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_allAdsProvider),
          color: const Color(0xFF007AFF),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: ads.length,
            itemBuilder: (context, index) {
              return _AdCard(
                  ad: ads[index], ref: ref, surfaceColor: surfaceColor);
            },
          ),
        );
      },
    );
  }
}

class _AdCard extends StatefulWidget {
  final Map<String, dynamic> ad;
  final WidgetRef ref;
  final Color surfaceColor;
  const _AdCard(
      {required this.ad, required this.ref, required this.surfaceColor});

  @override
  State<_AdCard> createState() => _AdCardState();
}

class _AdCardState extends State<_AdCard> {
  bool _isApproving = false;
  bool _isRejecting = false;
  bool _isDeleting = false;
  bool _done = false;

  Future<void> _approve() async {
    final reason = await _showReasonDialog(
        'Approve Ad', 'Enter approval reason (optional)');
    if (reason == null) return;

    setState(() => _isApproving = true);
    try {
      await widget.ref
          .read(dashboardRepositoryProvider)
          .approveAd(widget.ad['id'], reason: reason);
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_allAdsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ad approved and activated!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isApproving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Future<void> _reject() async {
    final reason = await _showReasonDialog(
        'Reject Ad', 'Enter rejection reason (required)',
        required: true);
    if (reason == null) return;

    setState(() => _isRejecting = true);
    try {
      await widget.ref
          .read(dashboardRepositoryProvider)
          .rejectAd(widget.ad['id'], reason: reason);
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_allAdsProvider);
      }
    } catch (e) {
      if (mounted) setState(() => _isRejecting = false);
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Ad?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text(
            'Are you sure you want to permanently delete this advertisement? This action cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isDeleting = true);
    try {
      await widget.ref
          .read(dashboardRepositoryProvider)
          .deleteAd(widget.ad['id']);
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_allAdsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ad deleted successfully'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<String?> _showReasonDialog(String title, String hint,
      {bool required = false}) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
            ),
            validator: required
                ? (v) => v!.isEmpty ? 'Reason is required' : null
                : null,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: title.contains('Approve')
                  ? const Color(0xFF10B981)
                  : Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(title.split(' ').first),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = widget.surfaceColor;
    final detailsBg = isDark
        ? Colors.black.withValues(alpha: 0.2)
        : Colors.grey.withValues(alpha: 0.05);
    final mediaUrls = widget.ad['media_urls'] as List?;
    final firstImage = (mediaUrls != null && mediaUrls.isNotEmpty)
        ? mediaUrls.first as String?
        : null;
    final profile = widget.ad['profiles'] as Map<String, dynamic>? ?? {};

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.grey.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (firstImage != null)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: AdMediaView(
                  url: firstImage,
                  isMuted: false,
                  isVideo:
                      widget.ad['type']?.toString().toLowerCase() == 'video',
                ),
              ),
            )
          else
            Container(
                height: 100,
                decoration: BoxDecoration(
                    color: detailsBg,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(20))),
                child: const Center(
                    child: Icon(Icons.campaign_rounded,
                        color: Color(0xFF475569), size: 40))),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.ad['title'] ?? 'Untitled Ad',
                              style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900)),
                          if (profile['username'] != null)
                            Text('by @${profile['username']}',
                                style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFF64748B)
                                        : Colors.black45,
                                    fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isDeleting ? null : _delete,
                      icon: _isDeleting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.grey))
                          : const Icon(Icons.delete_outline_rounded,
                              color: Colors.redAccent),
                      tooltip: 'Delete Ad',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Badge(
                      label: widget.ad['status']?.toString().toUpperCase() ??
                          'PENDING',
                      color: _getStatusColor(widget.ad['status']),
                    ),
                    const SizedBox(width: 8),
                    _Badge(
                      label: widget.ad['type']?.toString().toUpperCase() ??
                          'BANNER',
                      color: Colors.blue,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _InfoRow(
                    icon: Icons.payments_outlined,
                    label: 'Budget',
                    value: '${widget.ad['budget'] ?? 0} RWF',
                    valueColor: const Color(0xFF10B981),
                    isDark: isDark),
                const SizedBox(height: 20),
                if (widget.ad['status'] == 'pending')
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _isRejecting || _isApproving ? null : _reject,
                          icon: _isRejecting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.red))
                              : const Icon(Icons.close_rounded, size: 16),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed:
                              _isApproving || _isRejecting ? null : _approve,
                          icon: _isApproving
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check_rounded, size: 16),
                          label: const Text('Approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── HELPERS ─────────────────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final bool isDark;
  const _InfoRow(
      {required this.icon,
      required this.label,
      required this.value,
      this.valueColor,
      required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon,
            size: 16, color: isDark ? const Color(0xFF64748B) : Colors.black45),
        const SizedBox(width: 8),
        Text('$label:',
            style: TextStyle(
                color: isDark ? const Color(0xFF64748B) : Colors.black45,
                fontSize: 13)),
        const SizedBox(width: 6),
        Expanded(
            child: Text(value,
                style: TextStyle(
                    color: valueColor ??
                        (isDark ? Colors.white70 : Colors.black87),
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  const _EmptyState(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 60, color: color.withValues(alpha: 0.2)),
          const SizedBox(height: 20),
          Text(title,
              style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(subtitle,
              style: TextStyle(
                  color: isDark ? const Color(0xFF64748B) : Colors.black45,
                  fontSize: 14),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ActivityList extends ConsumerWidget {
  final Color surfaceColor;
  const _ActivityList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            indicatorSize: TabBarIndicatorSize.label,
            tabs: [
              Tab(text: 'All Orders'),
              Tab(text: 'All Bookings'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _GlobalOrdersList(),
                _GlobalBookingsList(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlobalOrdersList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(_allOrdersProvider);
    return ordersAsync.when(
      data: (orders) {
        if (orders.isEmpty) {
          return const _EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'No Orders',
            subtitle: 'No orders found across the platform.',
            color: Colors.blue,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            final buyer = order['profiles'];
            final product = order['products'];
            final seller = order['seller'];

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                title: Text(product?['name'] ?? 'Unknown Product',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    'Buyer: ${buyer?['username']} • Seller: ${seller?['username']}'),
                trailing: Text('${order['status']}'.toUpperCase(),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 10)),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }
}

class _GlobalBookingsList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(_allBookingsProvider);
    return bookingsAsync.when(
      data: (bookings) {
        if (bookings.isEmpty) {
          return const _EmptyState(
            icon: Icons.calendar_month_rounded,
            title: 'No Bookings',
            subtitle: 'No house bookings found across the platform.',
            color: Colors.purple,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            final booking = bookings[index];
            final user = booking['profiles'];
            final house = booking['houses'];
            final owner = booking['owner'];

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                title: Text(house?['title'] ?? 'Unknown House',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    'Guest: ${user?['username']} • Owner: ${owner?['username']}'),
                trailing: Text('${booking['status']}'.toUpperCase(),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 10)),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }
}

class _RewardsList extends ConsumerWidget {
  final Color surfaceColor;
  const _RewardsList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewardsAsync = ref.watch(_pendingRewardsProvider);

    return rewardsAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF007AFF))),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: e.toString(),
        color: Colors.red,
      ),
      data: (rewards) {
        if (rewards.isEmpty) {
          return const _EmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: 'All Done!',
            subtitle: 'No pending reward claims to verify',
            color: Color(0xFF10B981),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_pendingRewardsProvider),
          color: const Color(0xFF007AFF),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: rewards.length,
            itemBuilder: (context, index) {
              return _RewardCard(
                  claim: rewards[index], ref: ref, surfaceColor: surfaceColor);
            },
          ),
        );
      },
    );
  }
}

class _RewardCard extends StatefulWidget {
  final AdRewardClaim claim;
  final WidgetRef ref;
  final Color surfaceColor;
  const _RewardCard(
      {required this.claim, required this.ref, required this.surfaceColor});

  @override
  State<_RewardCard> createState() => _RewardCardState();
}

class _RewardCardState extends State<_RewardCard> {
  bool _isProcessing = false;
  bool _done = false;

  Future<void> _process(bool approve) async {
    final action = approve ? 'Approve' : 'Reject';
    final reasonController = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action Reward Claim'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Are you sure you want to $action this proof?'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                hintText: 'Notes/Reason (optional)',
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action,
                style: TextStyle(
                    color: approve ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isProcessing = true);
    try {
      await widget.ref.read(dashboardRepositoryProvider).verifyRewardClaim(
            widget.claim.id,
            approve: approve,
            reason: reasonController.text.trim(),
          );
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_pendingRewardsProvider);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.amber.withValues(alpha: 0.1),
              child: const Icon(Icons.person, color: Colors.amber),
            ),
            title: Text('@${widget.claim.username ?? "Unknown"}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle:
                Text('Ad: ${widget.claim.adTitle ?? "Unknown"}', maxLines: 1),
            trailing: Text(
              '${widget.claim.amount.toStringAsFixed(2)} RWF',
              style: const TextStyle(
                  fontWeight: FontWeight.w900, color: Color(0xFF10B981)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.language, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text('IP: ${widget.claim.ipAddress}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => Dialog(
                          child: Stack(
                            children: [
                              InteractiveViewer(
                                  child: Image.network(
                                      widget.claim.screenshotUrl)),
                              Positioned(
                                right: 10,
                                top: 10,
                                child: CircleAvatar(
                                  backgroundColor: Colors.black54,
                                  child: IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.white),
                                    onPressed: () => Navigator.pop(ctx),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.withValues(alpha: 0.1),
                      foregroundColor: Colors.blue,
                      elevation: 0,
                    ),
                    child: const Text('View Proof'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _isProcessing ? null : () => _process(false),
                  icon: const Icon(Icons.close, color: Colors.red),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: _isProcessing ? null : () => _process(true),
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

Color _getStatusColor(dynamic status) {
  final s = status?.toString().toLowerCase();
  switch (s) {
    case 'active':
    case 'approved':
    case 'completed':
      return const Color(0xFF10B981);
    case 'pending':
      return const Color(0xFFF59E0B);
    case 'rejected':
      return Colors.redAccent;
    case 'failed':
    case 'expired':
      return Colors.grey;
    default:
      return Colors.blue;
  }
}

class _WithdrawalsList extends ConsumerWidget {
  final Color surfaceColor;
  const _WithdrawalsList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final withdrawalsAsync = ref.watch(_pendingWithdrawalsProvider);

    return withdrawalsAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF007AFF))),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: e.toString(),
        color: Colors.red,
      ),
      data: (withdrawals) {
        if (withdrawals.isEmpty) {
          return const _EmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: 'No Pending Withdrawals',
            subtitle: 'All withdrawal requests have been processed.',
            color: Color(0xFF10B981),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_pendingWithdrawalsProvider),
          color: const Color(0xFF007AFF),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: withdrawals.length,
            itemBuilder: (context, index) {
              return _WithdrawalCard(
                  withdrawal: withdrawals[index],
                  ref: ref,
                  surfaceColor: surfaceColor);
            },
          ),
        );
      },
    );
  }
}

class _WithdrawalCard extends StatefulWidget {
  final Map<String, dynamic> withdrawal;
  final WidgetRef ref;
  final Color surfaceColor;
  const _WithdrawalCard(
      {required this.withdrawal,
      required this.ref,
      required this.surfaceColor});

  @override
  State<_WithdrawalCard> createState() => _WithdrawalCardState();
}

class _WithdrawalCardState extends State<_WithdrawalCard> {
  bool _isProcessing = false;
  bool _done = false;

  Future<void> _markAsPaid() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Payment'),
        content: Text(
            'Confirm that you have paid ${widget.withdrawal['amount']} RWF to ${widget.withdrawal['phone']} via ${widget.withdrawal['method']?.toUpperCase()}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Paid',
                style: TextStyle(
                    color: Colors.green, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isProcessing = true);
    try {
      final source = widget.withdrawal['source'] ?? 'earnings';

      if (source == 'rewards') {
        await widget.ref.read(dashboardRepositoryProvider).markWithdrawalAsPaid(
              widget.withdrawal['id'],
            );
      } else {
        await widget.ref
            .read(dashboardRepositoryProvider)
            .updateWithdrawalStatus(
              widget.withdrawal['id'],
              'completed',
            );
      }
      if (mounted) {
        setState(() => _done = true);
        widget.ref.invalidate(_pendingWithdrawalsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Withdrawal marked as completed!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile =
        widget.withdrawal['profiles'] as Map<String, dynamic>? ?? {};
    final method =
        widget.withdrawal['method']?.toString().toUpperCase() ?? 'MOMO';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.red.withValues(alpha: 0.1),
              child: const Icon(Icons.account_balance_wallet_rounded,
                  color: Colors.redAccent),
            ),
            title: Row(
              children: [
                Text('@${profile['username'] ?? "Unknown"}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                _Badge(
                  label:
                      (widget.withdrawal['source'] ?? 'earnings').toUpperCase(),
                  color: widget.withdrawal['source'] == 'rewards'
                      ? Colors.amber
                      : Colors.blue,
                ),
              ],
            ),
            subtitle: Text(
                'Method: $method • Phone: ${widget.withdrawal['phone']}',
                maxLines: 1),
            trailing: Text(
              '${widget.withdrawal['amount']} RWF',
              style: const TextStyle(
                  fontWeight: FontWeight.w900, color: Colors.redAccent),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _markAsPaid,
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Mark as Paid'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── ANNOUNCEMENTS TAB ──────────────────────────────────────────────────────

class _AnnouncementsList extends ConsumerWidget {
  final Color surfaceColor;
  const _AnnouncementsList({required this.surfaceColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcementsAsync = ref.watch(allAnnouncementsProvider);

    return announcementsAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF007AFF))),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Failed to load',
        subtitle: e.toString(),
        color: Colors.red,
      ),
      data: (announcements) {
        if (announcements.isEmpty) {
          return const _EmptyState(
            icon: Icons.notifications_off_outlined,
            title: 'No Announcements',
            subtitle: 'You haven\'t posted any global broadcasts yet.',
            color: Color(0xFF007AFF),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(allAnnouncementsProvider),
          color: const Color(0xFF007AFF),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: announcements.length,
            itemBuilder: (context, index) {
              final ann = announcements[index];
              return _AnnouncementCard(ann: ann, surfaceColor: surfaceColor);
            },
          ),
        );
      },
    );
  }
}

class _AnnouncementCard extends ConsumerStatefulWidget {
  final Map<String, dynamic> ann;
  final Color surfaceColor;
  const _AnnouncementCard({required this.ann, required this.surfaceColor});

  @override
  ConsumerState<_AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends ConsumerState<_AnnouncementCard> {
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.campaign_rounded,
                  color: Color(0xFF007AFF), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.ann['message'] ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: _isDeleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.delete_outline_rounded,
                        color: Colors.red, size: 20),
                onPressed: _isDeleting ? null : () => _delete(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            DateFormat('MMM dd, yyyy • HH:mm')
                .format(DateTime.parse(widget.ann['created_at'])),
            style: TextStyle(
                fontSize: 11, color: Colors.grey.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Announcement?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('This will remove the broadcast for all users.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold))),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isDeleting = true);
    try {
      await ref
          .read(dashboardRepositoryProvider)
          .deleteAnnouncement(widget.ann['id']);
      ref.invalidate(allAnnouncementsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Announcement deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}


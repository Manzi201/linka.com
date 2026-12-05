import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'package:linka_app/core/widgets/linka_back_button.dart';
import 'package:linka_app/core/localization/app_translations.dart';
import '../../data/dashboard_repository.dart';
import 'order_tracking_screen.dart';

final myOrdersProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];

  final response = await Supabase.instance.client
      .from('orders')
      .select(
          '*, products(name, price, images), profiles!orders_seller_id_fkey(username, full_name, profile_image)')
      .eq('buyer_id', userId)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(response);
});

final myBookingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];

  final response = await Supabase.instance.client
      .from('bookings')
      .select(
          '*, houses(title, price, images), profiles!bookings_owner_id_fkey(username, full_name, profile_image)')
      .eq('user_id', userId)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(response);
});

final myRewardsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return [];

  final response = await Supabase.instance.client
      .from('ad_reward_claims')
      .select('*, ads(title)')
      .eq('user_id', userId)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(response);
});

class MyActivityScreen extends ConsumerWidget {
  const MyActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(language, key);
    final userId = Supabase.instance.client.auth.currentUser?.id;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: const LinkaBackButton(),
          title: Text(t('my_activity'),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          actions: [
            TextButton(
              onPressed: () => _showClearDialog(context, ref, userId, t),
              child: Text(t('clear'),
                  style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w900,
                      fontSize: 13)),
            ),
          ],
          bottom: TabBar(
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Theme.of(context).colorScheme.primary,
            tabs: [
              Tab(text: t('orders')),
              Tab(text: t('bookings')),
              Tab(text: t('rewards')),
            ],
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
        ),
        body: LinkaBackground(
          child: TabBarView(
            children: [
              _OrdersTab(),
              _BookingsTab(),
              _RewardsTab(),
            ],
          ),
        ),
      ),
    );
  }

  void _showClearDialog(BuildContext context, WidgetRef ref, String? userId,
      String Function(String) t) {
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('clear_activity_title'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: Text(t('clear_activity_desc'),
            style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('cancel'),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () async {
              try {
                await ref
                    .read(dashboardRepositoryProvider)
                    .clearUserActivity(userId);
                ref.invalidate(myOrdersProvider);
                ref.invalidate(myBookingsProvider);
                ref.invalidate(myRewardsProvider);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t('cleared'))),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${t('error')}: $e')),
                  );
                }
              }
            },
            child: Text(t('clear'),
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _OrdersTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(myOrdersProvider);
    final theme = Theme.of(context);

    return ordersAsync.when(
      data: (orders) {
        if (orders.isEmpty) {
          return _buildEmpty(
              context,
              theme,
              '📦',
              'No orders yet',
              'Your purchased items will appear here.',
              () => ref.refresh(myOrdersProvider));
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(myOrdersProvider.future),
          color: theme.colorScheme.primary,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) => _OrderCard(order: orders[index]),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _buildError(
          context, theme, e.toString(), () => ref.refresh(myOrdersProvider)),
    );
  }

  Widget _buildEmpty(BuildContext context, ThemeData theme, String emoji,
      String title, String subtitle, VoidCallback onRefresh) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: theme.colorScheme.onSurface)),
          const SizedBox(height: 6),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh',
                style: TextStyle(fontWeight: FontWeight.w900)),
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(
      BuildContext context, ThemeData theme, String err, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 52, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            const Text('Something went wrong',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 8),
            Text(err,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);
    final theme = Theme.of(context);

    return bookingsAsync.when(
      data: (bookings) {
        if (bookings.isEmpty) {
          return _buildEmpty(
              context,
              theme,
              '🏠',
              'No bookings yet',
              'Your house bookings will appear here.',
              () => ref.refresh(myBookingsProvider));
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(myBookingsProvider.future),
          color: theme.colorScheme.primary,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, index) =>
                _BookingCard(booking: bookings[index]),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _buildError(
          context, theme, e.toString(), () => ref.refresh(myBookingsProvider)),
    );
  }

  Widget _buildEmpty(BuildContext context, ThemeData theme, String emoji,
      String title, String subtitle, VoidCallback onRefresh) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: theme.colorScheme.onSurface)),
          const SizedBox(height: 6),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh',
                style: TextStyle(fontWeight: FontWeight.w900)),
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(
      BuildContext context, ThemeData theme, String err, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 52, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            const Text('Something went wrong',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 8),
            Text(err,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final product = order['products'];
    final seller = order['profiles'];
    final status = order['status'] ?? 'pending';
    final date = DateTime.parse(order['created_at']);
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrderTrackingScreen(order: order),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: order['selected_image'] != null
                          ? DecorationImage(
                              image: NetworkImage(order['selected_image']),
                              fit: BoxFit.cover)
                          : (product['images']?.isNotEmpty == true
                              ? DecorationImage(
                                  image: NetworkImage(product['images'][0]),
                                  fit: BoxFit.cover)
                              : null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product['name'] ?? 'Product',
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                        Text('Seller: ${seller['username']}',
                            style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.6))),
                      ],
                    ),
                  ),
                  _StatusBadge(status: status),
                ],
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(DateFormat('MMM dd, yyyy').format(date),
                      style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.4))),
                  Text('${product['price']} RWF',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final house = booking['houses'];
    final owner = booking['profiles'];
    final status = booking['status'] ?? 'pending';
    final date = DateTime.parse(booking['created_at']);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  image: house['images']?.isNotEmpty == true
                      ? DecorationImage(
                          image: NetworkImage(house['images'][0]),
                          fit: BoxFit.cover)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(house['title'] ?? 'House',
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text('Owner: ${owner['username']}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6))),
                  ],
                ),
              ),
              _StatusBadge(status: status),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat('MMM dd, yyyy').format(date),
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.4))),
              Text('${house['price']} RWF',
                  style: const TextStyle(fontWeight: FontWeight.w900)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RewardsTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends ConsumerState<_RewardsTab> {
  final Set<String> _selectedIds = {};
  bool _isWithdrawing = false;

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(language, key);
    final rewardsAsync = ref.watch(myRewardsProvider);
    final theme = Theme.of(context);

    return rewardsAsync.when(
      data: (rewards) {
        // Filter out paid/withdrawn rewards - they should not appear in activity list
        final visibleRewards = rewards
            .where((r) => r['status'] != 'paid' && r['status'] != 'withdrawn')
            .toList();

        if (visibleRewards.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎁', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(t('no_rewards_title'),
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: theme.colorScheme.onSurface)),
                const SizedBox(height: 6),
                Text(t('no_rewards_desc'),
                    style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.5))),
              ],
            ),
          );
        }

        // Separate approved (selectable) from pending/rejected
        final approvedRewards =
            visibleRewards.where((r) => r['status'] == 'approved').toList();
        final otherRewards =
            visibleRewards.where((r) => r['status'] != 'approved').toList();

        // Calculate total selected amount
        double selectedTotal = 0;
        for (final r in approvedRewards) {
          if (_selectedIds.contains(r['id'])) {
            selectedTotal += (r['amount'] as num).toDouble();
          }
        }

        return Column(
          children: [
            // Info bar with min threshold
            if (approvedRewards.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        size: 18, color: Color(0xFF10B981)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Minimum withdrawal: 1,000 FRW • Max 2x/day',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    if (approvedRewards.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_selectedIds.length == approvedRewards.length) {
                              _selectedIds.clear();
                            } else {
                              _selectedIds.clear();
                              for (var r in approvedRewards) {
                                _selectedIds.add(r['id']);
                              }
                            }
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _selectedIds.length == approvedRewards.length
                              ? 'Deselect All'
                              : 'Select All',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF10B981)),
                        ),
                      ),
                  ],
                ),
              ),

            // Rewards list
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(myRewardsProvider.future),
                color: theme.colorScheme.primary,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Approved rewards (selectable)
                    ...approvedRewards.map((reward) {
                      final isSelected = _selectedIds.contains(reward['id']);
                      return _SelectableRewardCard(
                        reward: reward,
                        isSelected: isSelected,
                        onToggle: () {
                          setState(() {
                            if (isSelected) {
                              _selectedIds.remove(reward['id']);
                            } else {
                              _selectedIds.add(reward['id']);
                            }
                          });
                        },
                      );
                    }),
                    // Other rewards (pending/rejected, not selectable)
                    ...otherRewards
                        .map((reward) => _RewardCard(reward: reward)),
                  ],
                ),
              ),
            ),

            // Bottom bar with withdraw button
            if (_selectedIds.isNotEmpty)
              Container(
                padding: EdgeInsets.fromLTRB(
                    20, 12, 20, MediaQuery.of(context).padding.bottom + 12),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_selectedIds.length} selected',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        Text(
                          '${selectedTotal.toStringAsFixed(0)} FRW',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: _isWithdrawing || selectedTotal < 1000
                          ? null
                          : () => _showWithdrawRewardDialog(
                              context, selectedTotal, approvedRewards),
                      icon: _isWithdrawing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.account_balance_wallet_rounded,
                              size: 18),
                      label: Text(
                        selectedTotal < 1000 ? 'Min 1,000 FRW' : 'Withdraw',
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedTotal >= 1000
                            ? const Color(0xFF10B981)
                            : Colors.grey,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 14),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  void _showWithdrawRewardDialog(BuildContext context, double total,
      List<Map<String, dynamic>> approvedRewards) {
    final theme = Theme.of(context);
    String method = 'momo';
    final phoneController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Row(
            children: [
              Icon(Icons.account_balance_wallet_rounded,
                  color: Color(0xFF10B981)),
              SizedBox(width: 10),
              Text('Withdraw Rewards',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Text('Total Amount',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text('${total.toStringAsFixed(0)} FRW',
                        style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10B981))),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('Payment Method',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _MethodChip(
                      label: 'MoMo',
                      icon: Icons.phone_android_rounded,
                      isSelected: method == 'momo',
                      onTap: () => setDialogState(() => method = 'momo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MethodChip(
                      label: 'Airtel',
                      icon: Icons.phone_iphone_rounded,
                      isSelected: method == 'airtel',
                      onTap: () => setDialogState(() => method = 'airtel'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: '078XXXXXXX',
                  labelText: 'Phone Number',
                  prefixIcon: const Icon(Icons.phone_rounded, size: 20),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: TextStyle(color: theme.colorScheme.onSurface)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (phoneController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Please enter a phone number')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                await _executeWithdraw(
                    total, method, phoneController.text.trim());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: const Text('Confirm',
                  style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _executeWithdraw(
      double total, String method, String phone) async {
    setState(() => _isWithdrawing = true);
    try {
      await ref.read(dashboardRepositoryProvider).requestRewardWithdrawal(
            claimIds: _selectedIds.toList(),
            totalAmount: total,
            method: method,
            phone: phone,
          );
      _selectedIds.clear();
      ref.invalidate(myRewardsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Withdrawal request submitted! Admin will process it shortly.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isWithdrawing = false);
    }
  }
}

class _MethodChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _MethodChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF10B981).withValues(alpha: 0.15)
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF10B981) : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18,
                color: isSelected ? const Color(0xFF10B981) : Colors.grey),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: isSelected ? const Color(0xFF10B981) : Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class _SelectableRewardCard extends StatelessWidget {
  final Map<String, dynamic> reward;
  final bool isSelected;
  final VoidCallback onToggle;

  const _SelectableRewardCard({
    required this.reward,
    required this.isSelected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final ad = reward['ads'];
    final amount = reward['amount'] ?? 0;
    final date = DateTime.parse(reward['created_at']);
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF10B981).withValues(alpha: 0.08)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF10B981).withValues(alpha: 0.5)
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            // Checkbox
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color:
                    isSelected ? const Color(0xFF10B981) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF10B981)
                      : theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check_rounded,
                      size: 16, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            // Icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.stars_rounded, color: Color(0xFF10B981)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ad?['title'] ?? 'Video Ad Reward',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  Text(DateFormat('MMM dd, yyyy').format(date.toLocal()),
                      style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5))),
                ],
              ),
            ),
            Text('+$amount FRW',
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF10B981),
                    fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  final Map<String, dynamic> reward;
  const _RewardCard({required this.reward});

  @override
  Widget build(BuildContext context) {
    final ad = reward['ads'];
    final status = reward['status'] ?? 'pending';
    final amount = reward['amount'] ?? 0;
    final date = DateTime.parse(reward['created_at']);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.stars_rounded, color: Colors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ad['title'] ?? 'Video Ad Reward',
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text('Amount: $amount RWF',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6))),
                  ],
                ),
              ),
              _StatusBadge(status: status),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat('MMM dd, yyyy HH:mm').format(date.toLocal()),
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.4))),
              Text('+$amount RWF',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, color: Colors.green)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (status) {
      case 'approved':
      case 'completed':
        color = Colors.green;
        break;
      case 'paid':
        color = Colors.blue;
        break;
      case 'withdrawn':
        color = Colors.indigo;
        break;
      case 'rejected':
      case 'cancelled':
        color = Colors.red;
        break;
      default:
        color = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        status.toUpperCase(),
        style:
            TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}


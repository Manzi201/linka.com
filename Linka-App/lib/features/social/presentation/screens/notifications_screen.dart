import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/social_repository.dart';
import 'user_profile_view_screen.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../../../core/widgets/linka_back_button.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final deletedIds = ref.watch(deletedNotificationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 70,
        leading: const LinkaBackButton(),
        title: Text(
          'Notifications',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all_rounded, size: 22),
            onPressed: () async {
              final user = Supabase.instance.client.auth.currentUser;
              if (user != null) {
                await ref
                    .read(socialRepositoryProvider)
                    .markAllNotificationsAsSeen(user.id);
                // Invalidate the provider to trigger a reload
                ref.invalidate(notificationsProvider);
              }
            },
          ),
        ],
      ),
      body: LinkaBackground(
        child: notificationsAsync.when(
          data: (rawNotifications) {
            // Filter out locally deleted notifications to avoid Dismissible crash
            final notifications = rawNotifications
                .where((n) => !deletedIds.contains(n['id']))
                .toList();

            if (notifications.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.notifications_none_rounded,
                        size: 80,
                        color:
                            theme.colorScheme.primary.withValues(alpha: 0.2)),
                    const SizedBox(height: 16),
                    Text(
                      'No notifications yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () => ref.refresh(notificationsProvider.future),
              child: ListView.separated(
                itemCount: notifications.length,
                padding: const EdgeInsets.symmetric(vertical: 8),
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: theme.dividerColor.withValues(alpha: 0.1),
                  indent: 80,
                ),
                itemBuilder: (context, index) {
                  final notification = notifications[index];
                  return _buildNotificationTile(
                      context, ref, notification, isDark);
                },
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              Center(child: Text('Error loading notifications: $e')),
        ),
      ),
    );
  }

  Widget _buildNotificationTile(BuildContext context, WidgetRef ref,
      Map<String, dynamic> data, bool isDark) {
    final type = data['type'] as String;
    final title = data['title'] as String;
    final subtitle = data['subtitle'] as String;
    final isSeen = data['is_seen'] as bool? ?? false;
    final createdAt = DateTime.parse(data['created_at'] as String);
    final theme = Theme.of(context);

    IconData icon = Icons.notifications;
    Color iconColor = Colors.blue;

    switch (type) {
      case 'follow':
        icon = Icons.person_add_rounded;
        iconColor = const Color(0xFF6366F1);
        break;
      case 'product_like':
        icon = Icons.favorite_rounded;
        iconColor = const Color(0xFFFF008A);
        break;
      case 'message':
        icon = Icons.chat_bubble_rounded;
        iconColor = const Color(0xFF10B981);
        break;
      case 'ad_trending':
        icon = Icons.trending_up_rounded;
        iconColor = const Color(0xFFFF7A00);
        break;
      case 'story_like':
        icon = Icons.favorite_rounded;
        iconColor = const Color(0xFFFF2E74);
        break;
      case 'story_reply':
        icon = Icons.reply_rounded;
        iconColor = const Color(0xFFBF59CF);
        break;
      default:
        icon = Icons.notifications_rounded;
        iconColor = theme.colorScheme.primary;
    }

    return Dismissible(
      key: Key(data['id'] as String),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: Colors.redAccent,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (direction) {
        final notificationId = data['id'] as String;
        // 1. Mark as deleted locally IMMEDIATELY (sync) so Dismissible is happy
        ref.read(deletedNotificationsProvider.notifier).update((state) => {
              ...state,
              notificationId,
            });

        // 2. Perform actual deletion in background
        ref.read(socialRepositoryProvider).deleteNotification(notificationId);
      },
      child: Container(
        color: isSeen
            ? Colors.transparent
            : theme.colorScheme.primary.withValues(alpha: 0.05),
        child: ListTile(
          onTap: () {
            ref
                .read(socialRepositoryProvider)
                .markNotificationAsSeen(data['id'] as String);

            // Navigation logic based on type
            if (type == 'follow' && data['actor_id'] != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      UserProfileViewScreen(userId: data['actor_id'] as String),
                ),
              );
            }
          },
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: isSeen ? FontWeight.w700 : FontWeight.w900,
              fontSize: 13,
              color: theme.colorScheme.onSurface,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatTime(createdAt),
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          trailing: !isSeen
              ? Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt).abs();
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    if (diff.inSeconds > 5) return '${diff.inSeconds}s ago';
    return 'Just now';
  }
}


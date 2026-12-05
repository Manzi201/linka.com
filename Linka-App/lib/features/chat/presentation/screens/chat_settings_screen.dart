import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../data/chat_settings_provider.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'wallpaper_picker_screen.dart';
import 'manage_storage_screen.dart';
import '../../../social/presentation/screens/friends_screen.dart';
import '../../../social/presentation/screens/friend_requests_screen.dart';
import '../../../social/presentation/screens/people_screen.dart';

class ChatSettingsScreen extends ConsumerWidget {
  const ChatSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    final theme = Theme.of(context);
    final currentLang = ref.watch(languageProvider);
    final isDark = theme.brightness == Brightness.dark;
    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(t('chat_settings'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        leading: const LinkaBackButton(),
        
        elevation: 0,
        centerTitle: true,
      ),
      body: LinkaBackground(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            _buildSectionHeader(context, t('app_appearance')),
            const SizedBox(height: 12),
            _buildThemeSelector(context, ref, settings, theme, isDark, t),
            _buildWallpaperSelector(context, ref, settings, theme, isDark, t),
            const SizedBox(height: 24),
            _buildSectionHeader(context, t('network_and_people')),
            const SizedBox(height: 12),
            _buildListTile(
              context,
              t('friends'),
              t('manage_your_friends'),
              Icons.people_alt_rounded,
              const Color(0xFF007AFF),
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsScreen())),
              theme,
              isDark,
            ),
            _buildListTile(
              context,
              t('friend_requests'),
              t('view_pending_requests'),
              Icons.person_add_alt_1_rounded,
              const Color(0xFFFF7A00),
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendRequestsScreen())),
              theme,
              isDark,
            ),
            _buildListTile(
              context,
              t('discover_people'),
              t('find_new_people'),
              Icons.public_rounded,
              const Color(0xFF6366F1),
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PeopleScreen(showBackButton: true))),
              theme,
              isDark,
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, t('privacy')),
            const SizedBox(height: 12),
            _buildSwitchTile(
                t('read_receipts'),
                t('read_receipts_desc'),
                settings.readReceipts,
                (v) =>
                    ref.read(chatSettingsProvider.notifier).setReadReceipts(v),
                theme,
                isDark),
            _buildSwitchTile(
                t('typing_indicators'),
                t('typing_indicators_desc'),
                settings.typingIndicators,
                (v) => ref
                    .read(chatSettingsProvider.notifier)
                    .setTypingIndicators(v),
                theme,
                isDark),
            _buildSwitchTile(
                t('last_seen_status'),
                t('last_seen_status_desc'),
                settings.lastSeen,
                (v) => ref.read(chatSettingsProvider.notifier).setLastSeen(v),
                theme,
                isDark),
            const SizedBox(height: 24),
            _buildSectionHeader(context, t('data_storage')),
            const SizedBox(height: 12),
            _buildListTile(
              context,
              t('manage_storage'),
              t('clear_unused_media'),
              Icons.storage_rounded,
              theme.colorScheme.primary,
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const ManageStorageScreen())),
              theme,
              isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildThemeSelector(
      BuildContext context,
      WidgetRef ref,
      ChatSettings settings,
      ThemeData theme,
      bool isDark,
      String Function(String) t) {
    return _buildListTile(
      context,
      t('chat_theme'),
      settings.themeType.name.toUpperCase(),
      Icons.palette_outlined,
      theme.colorScheme.primary,
      () => _showThemePicker(context, ref, settings, t),
      theme,
      isDark,
    );
  }

  void _showThemePicker(BuildContext context, WidgetRef ref,
      ChatSettings settings, String Function(String) t) {
    showModalBottomSheet(
      context: context,
      
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('choose_chat_theme'),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: ChatThemeType.values.map((type) {
                final isSelected = settings.themeType == type;
                return GestureDetector(
                  onTap: () {
                    ref.read(chatSettingsProvider.notifier).setTheme(type);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).primaryColor
                          : Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      type.name.toUpperCase(),
                      style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w900,
                          fontSize: 12),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildWallpaperSelector(
      BuildContext context,
      WidgetRef ref,
      ChatSettings settings,
      ThemeData theme,
      bool isDark,
      String Function(String) t) {
    return _buildListTile(
      context,
      t('chat_wallpaper'),
      settings.wallpaperPath ?? t('default_pattern'),
      Icons.wallpaper_rounded,
      Colors.purple,
      () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const WallpaperPickerScreen())),
      theme,
      isDark,
    );
  }

  Widget _buildSwitchTile(String title, String subtitle, bool value,
      ValueChanged<bool> onChanged, ThemeData theme, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
      ),
      child: SwitchListTile(
        title: Text(title,
            style:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
        subtitle: Text(subtitle,
            style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
        value: value,
        onChanged: onChanged,
        activeTrackColor: theme.colorScheme.primary.withValues(alpha: 0.5),
        activeThumbColor: theme.colorScheme.primary,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildListTile(
      BuildContext context,
      String title,
      String subtitle,
      IconData icon,
      Color color,
      VoidCallback onTap,
      ThemeData theme,
      bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
      ),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13.5)),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2)),
          ],
        ),
      ),
    );
  }
}


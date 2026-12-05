import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linka_app/core/widgets/linka_back_button.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import 'package:linka_app/core/services/storage_service.dart';
import '../../../../core/localization/app_translations.dart';

class ManageStorageScreen extends ConsumerStatefulWidget {
  const ManageStorageScreen({super.key});

  @override
  ConsumerState<ManageStorageScreen> createState() =>
      _ManageStorageScreenState();
}

class _ManageStorageScreenState extends ConsumerState<ManageStorageScreen> {
  double _cacheSize = 0;
  double _docSize = 0;
  double _totalSize = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final usage = await StorageService.getStorageUsage();
    if (mounted) {
      setState(() {
        _cacheSize = usage['cache'] ?? 0;
        _docSize = usage['documents'] ?? 0;
        _totalSize = usage['total'] ?? 0;
        _isLoading = false;
      });
    }
  }

  Future<void> _clearCache(String Function(String) t) async {
    await StorageService.clearCache();
    await _loadStorage();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('cache_cleared')),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: const LinkaBackButton(),
        centerTitle: true,
        title: Text(
          t('manage_storage'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: LinkaBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadStorage,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildStorageOverview(theme, isDark, t),
                      const SizedBox(height: 32),
                      _buildSectionTitle(t('usage_details'), theme),
                      const SizedBox(height: 16),
                      _buildStorageItem(
                        icon: Icons.image_outlined,
                        title: '${t('photos')} & ${t('videos')}',
                        subtitle: StorageService.formatBytes(_docSize),
                        color: Colors.blue,
                        theme: theme,
                      ),
                      _buildStorageItem(
                        icon: Icons.settings_backup_restore_rounded,
                        title: t('clear_cache'),
                        subtitle: StorageService.formatBytes(_cacheSize),
                        color: Colors.orange,
                        theme: theme,
                      ),
                      const SizedBox(height: 32),
                      _buildSectionTitle(t('maintenance'), theme),
                      const SizedBox(height: 16),
                      _buildActionTile(
                        icon: Icons.delete_sweep_outlined,
                        title: t('clear_cache'),
                        subtitle: t('clear_cache_desc'),
                        onTap: () => _showPremiumClearConfirm(
                            context, t('clear_cache'), t),
                        theme: theme,
                        danger: true,
                      ),
                      _buildActionTile(
                        icon: Icons.auto_delete_outlined,
                        title: t('auto_cleanup'),
                        subtitle: t('auto_cleanup_desc'),
                        theme: theme,
                        trailing: Switch(
                          value: true,
                          onChanged: (v) {},
                          activeThumbColor: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildStorageOverview(
      ThemeData theme, bool isDark, String Function(String) t) {
    // Arbitrary total for progress indicator (e.g., 2GB limit for app data)
    const double limit = 2 * 1024 * 1024 * 1024;
    final double progress = (_totalSize / limit).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('used_storage'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    StorageService.formatBytes(_totalSize),
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.storage_rounded,
                    color: theme.colorScheme.primary, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              valueColor:
                  AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                  '${StorageService.formatBytes(limit - _totalSize)} ${t('free')}',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4))),
              Text('${t('target_limit')} 2.0 GB',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, ThemeData theme) {
    return Text(
      title,
      style: const TextStyle(
          fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.2),
    );
  }

  Widget _buildStorageItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required ThemeData theme,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
        ),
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
              child: Text(
                title,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required ThemeData theme,
    VoidCallback? onTap,
    Widget? trailing,
    bool danger = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(20),
            border:
                danger ? Border.all(color: Colors.red.withValues(alpha: 0.1)) : null,
          ),
          child: Row(
            children: [
              Icon(icon,
                  color: danger ? Colors.red : theme.colorScheme.primary,
                  size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: danger ? Colors.red : null,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }

  void _showPremiumClearConfirm(
      BuildContext context, String title, String Function(String) t) {
    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Dialog(
          
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111827) : Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delete_sweep_rounded,
                      color: Colors.red, size: 28),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 20),
                ),
                const SizedBox(height: 12),
                Text(
                  t('clear_cache_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 32),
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
                        child: Text(t('cancel'),
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _clearCache(t);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: Text(t('clear'),
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


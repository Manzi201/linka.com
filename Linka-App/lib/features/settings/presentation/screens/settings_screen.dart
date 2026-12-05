import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/navigation/navigation_provider.dart';
import 'help_center_screen.dart';
import 'about_linka_screen.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'data_settings_screen.dart';
import '../../../../core/widgets/linka_dropdown.dart';
import '../../../auth/presentation/screens/login_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameController = TextEditingController();
  bool _isLoading = false;
  File? _imageFile;

  // Settings states
  bool _twoFactorEnabled = false;
  bool _pushNotifications = true;
  bool _emailNotifications = true;

  // Update state
  final _shorebird = ShorebirdUpdater();
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameController.text = user?.userMetadata?['username'] ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _updateProfile() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(authRepositoryProvider).updateProfile(
            username: _nameController.text.trim(),
            imageFile: _imageFile,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update profile: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(languageProvider);
    final user = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final profileAsync = user != null
        ? ref.watch(userProfileStreamProvider(user.id))
        : const AsyncValue<Map<String, dynamic>?>.loading();

    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 70,
        leading: const LinkaBackButton(),
        title: Text(
          t('settings'),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('profile'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Center(
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: _pickImage,
                    child: profileAsync.when(
                      data: (profile) => CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey[200],
                        backgroundImage: _imageFile != null
                            ? FileImage(_imageFile!)
                            : (profile?['profile_image'] != null
                                ? NetworkImage(profile!['profile_image'])
                                : null) as ImageProvider?,
                        child: _imageFile == null &&
                                profile?['profile_image'] == null
                            ? const Icon(Icons.person,
                                size: 40, color: Colors.grey)
                            : null,
                      ),
                      loading: () => const CircleAvatar(
                        radius: 50,
                        child: CircularProgressIndicator(),
                      ),
                      error: (e, _) => const CircleAvatar(
                        radius: 50,
                        child: Icon(Icons.error),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF008A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt,
                          color: Colors.white, size: 16),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _nameController,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                labelText: 'Username',
                labelStyle: const TextStyle(fontSize: 12),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.person_outline, size: 20),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFFFF008A)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _updateProfile,
                  style: ElevatedButton.styleFrom(
                    
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Update Profile',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('language')),
            const SizedBox(height: 16),
            LinkaDropdown<AppLanguage>(
              value: currentLang,
              items: AppLanguage.values,
              itemLabel: (lang) => t('switch_to_${lang.name}'),
              prefixIcon: Icons.language_rounded,
              onChanged: (val) {
                if (val != null) {
                  ref.read(languageProvider.notifier).setLanguage(val);
                }
              },
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('app_appearance')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.dark_mode_rounded,
              title: t('dark_mode'),
              subtitle: 'Enable dark theme for the whole app',
              trailing: Switch(
                value: ref.watch(themeProvider) == ThemeMode.dark,
                onChanged: (val) {
                  ref.read(themeProvider.notifier).toggleTheme();
                },
                activeTrackColor:
                    theme.colorScheme.primary.withValues(alpha: 0.5),
                activeThumbColor: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            _buildColorPicker(theme),
            const SizedBox(height: 32),
            _buildSectionHeader(t('security_account')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.lock_outline_rounded,
              title: t('change_password'),
              subtitle: 'Update your login credentials',
              onTap: () {
                _showChangePasswordModal(context, theme, t);
              },
            ),
            _buildSettingItem(
              icon: Icons.security_rounded,
              title: t('two_factor'),
              subtitle: 'Add an extra layer of security',
              trailing: Switch(
                value: _twoFactorEnabled,
                onChanged: (val) => setState(() => _twoFactorEnabled = val),
                activeTrackColor:
                    const Color(0xFF6366F1).withValues(alpha: 0.5),
                activeThumbColor: const Color(0xFF6366F1),
              ),
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('notifications')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.notifications_active_outlined,
              title: t('push_notifications'),
              subtitle: 'Stay updated in real-time',
              trailing: Switch(
                value: _pushNotifications,
                onChanged: (val) => setState(() => _pushNotifications = val),
                activeTrackColor:
                    const Color(0xFF6366F1).withValues(alpha: 0.5),
                activeThumbColor: const Color(0xFF6366F1),
              ),
            ),
            _buildSettingItem(
              icon: Icons.alternate_email_rounded,
              title: t('email_notifications'),
              subtitle: 'Weekly digests and alerts',
              trailing: Switch(
                value: _emailNotifications,
                onChanged: (val) => setState(() => _emailNotifications = val),
                activeTrackColor:
                    const Color(0xFF6366F1).withValues(alpha: 0.5),
                activeThumbColor: const Color(0xFF6366F1),
              ),
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('privacy')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.visibility_outlined,
              title: t('profile_visibility'),
              subtitle: 'Control who can see your stats',
              color: Colors.teal,
              onTap: () {
                _showProfileVisibilityModal(context, theme, t);
              },
            ),
            _buildSettingItem(
              icon: Icons.block_flipped,
              title: t('blocked_users'),
              subtitle: 'Manage people you have restricted',
              color: Colors.redAccent,
              onTap: () {
                _showBlockedUsersModal(context, theme, t);
              },
            ),
            const SizedBox(height: 32),
            _buildSectionHeader('Network & Data'),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.data_usage_rounded,
              title: 'Data Usage & Saver',
              subtitle: 'Monitor and limit your daily MB usage',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DataSettingsScreen()),
                );
              },
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('app_updates')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.system_update_rounded,
              title: t('check_updates'),
              subtitle: _isCheckingUpdate
                  ? 'Checking for changes...'
                  : 'Get lastest fixes instantly',
              trailing: _isCheckingUpdate
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _isCheckingUpdate ? null : _handleManualUpdate,
            ),
            const SizedBox(height: 32),
            _buildSectionHeader(t('support_legal')),
            const SizedBox(height: 16),
            _buildSettingItem(
              icon: Icons.help_outline_rounded,
              title: t('help_center'),
              subtitle: 'Get support and read FAQs',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpCenterScreen()),
                );
              },
            ),
            _buildSettingItem(
              icon: Icons.info_outline_rounded,
              title: t('about_linka'),
              subtitle: 'Version 2.0.1 (Premium)',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutLinkaScreen()),
                );
              },
            ),
            const SizedBox(height: 48),
            Center(
              child: TextButton.icon(
                onPressed: () async {
                  final bool? confirm = await showDialog<bool>(
                    context: context,
                    builder: (BuildContext context) {
                      return AlertDialog(
                        backgroundColor: theme.scaffoldBackgroundColor,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28)),
                        title: Text(
                          t('logout_confirm_title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 20),
                        ),
                        content: Text(
                          t('logout_confirm_desc'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.7)),
                        ),
                        actionsAlignment: MainAxisAlignment.center,
                        actionsPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(t('cancel'),
                                style: TextStyle(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 40, // Minimized height
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(t('sign_out'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13)),
                            ),
                          ),
                        ],
                      );
                    },
                  );

                  if (confirm == true) {
                    ref.read(navigationProvider.notifier).state = 0;
                    await ref.read(authRepositoryProvider).signOut();
                    if (!context.mounted) return;
                    Navigator.of(context, rootNavigator: true)
                        .pushAndRemoveUntil(
                            MaterialPageRoute(
                                builder: (_) => const LoginScreen()),
                            (route) => false);
                  }
                },
                icon: const Icon(Icons.logout_rounded,
                    color: Colors.red, size: 16),
                label: Text(
                  t('sign_out'),
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.red.withValues(alpha: 0.1)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                '© 2026 Linka Inc. All Rights Reserved.',
                style: TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Future<void> _handleManualUpdate() async {
    setState(() => _isCheckingUpdate = true);
    try {
      final status = await _shorebird.checkForUpdate();
      if (!mounted) return;

      if (status == UpdateStatus.outdated) {
        final bool? confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Update Ready',
                style: TextStyle(fontWeight: FontWeight.w900)),
            content: const Text(
                'New improvements are ready for your app. Would you like to download them now?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Later')),
              ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Download')),
            ],
          ),
        );

        if (confirm == true) {
          await _shorebird.update();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Update ready! It will be applied on next restart.')),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your app is up to date!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update check failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingUpdate = false);
    }
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
          fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
    );
  }

  void _showChangePasswordModal(
      BuildContext context, ThemeData theme, String Function(String) t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 24,
          right: 24,
          top: 24,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Change Password',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 24),
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Current Password',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'New Password',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Confirm New Password',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Password updated successfully')),
                    );
                  },
                  child: const Text('Update Password',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void _showProfileVisibilityModal(
      BuildContext context, ThemeData theme, String Function(String) t) {
    int selectedVisibility = 0; // 0: Everyone, 1: Friends, 2: Only Me
    showModalBottomSheet(
      context: context,
      
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profile Visibility',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose who can see your profile details and posts.',
                    style: TextStyle(
                        fontSize: 13,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                  ),
                  const SizedBox(height: 24),
                  _buildVisibilityOption(0, 'Everyone', Icons.public,
                      selectedVisibility, setModalState, theme),
                  _buildVisibilityOption(
                      1,
                      'Friends Only',
                      Icons.people_alt_outlined,
                      selectedVisibility,
                      setModalState,
                      theme),
                  _buildVisibilityOption(2, 'Only Me', Icons.lock_outline,
                      selectedVisibility, setModalState, theme),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Profile visibility updated')),
                        );
                      },
                      child: const Text('Save Settings',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVisibilityOption(int index, String title, IconData icon,
      int selectedIndex, StateSetter setModalState, ThemeData theme) {
    final isSelected = index == selectedIndex;
    return InkWell(
      onTap: () {
        setModalState(() {
          selectedIndex = index;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.1)
              : theme.colorScheme.onSurface.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary.withValues(alpha: 0.5)
                  : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 15,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded,
                  color: theme.colorScheme.primary, size: 20),
          ],
        ),
      ),
    );
  }

  void _showBlockedUsersModal(
      BuildContext context, ThemeData theme, String Function(String) t) {
    showModalBottomSheet(
      context: context,
      
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Blocked Users',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.onSurface),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person_off_outlined,
                        size: 60,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.2)),
                    const SizedBox(height: 16),
                    Text(
                      'No blocked users',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Users you block will appear here.',
                      style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.4)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    required String subtitle,
    Color color = const Color(0xFF6366F1),
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing
              else if (onTap != null)
                Icon(Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColorPicker(ThemeData theme) {
    final currentColor = ref.watch(accentColorProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: currentColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child:
                    Icon(Icons.palette_rounded, color: currentColor, size: 18),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Accent Color',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    Text(
                      'Choose your favorite app color',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: availableAccentColors.map((accent) {
              final isSelected =
                  accent.color.toARGB32() == currentColor.toARGB32();
              return GestureDetector(
                onTap: () {
                  ref.read(accentColorProvider.notifier).setColor(accent.color);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.color,
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(color: Colors.white, width: 3)
                        : null,
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: accent.color.withValues(alpha: 0.4),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            )
                          ]
                        : [],
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white, size: 22)
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}


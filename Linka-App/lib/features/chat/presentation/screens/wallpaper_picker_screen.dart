import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/chat_settings_provider.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../../../core/widgets/linka_back_button.dart';

class WallpaperPickerScreen extends ConsumerWidget {
  const WallpaperPickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Chat Wallpaper',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        leading: const LinkaBackButton(),
        
        elevation: 0,
      ),
      body: LinkaBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(context, 'Current Wallpaper'),
              const SizedBox(height: 16),
              _buildCurrentPreview(settings, theme, isDark),
              const SizedBox(height: 32),
              _buildSectionTitle(context, 'Choose New'),
              const SizedBox(height: 16),
              _buildOption(
                context,
                'Default Doodle',
                'The classic Linka pattern',
                Icons.grid_4x4_rounded,
                Colors.indigo,
                () => ref.read(chatSettingsProvider.notifier).setWallpaper(
                    WallpaperType.defaultPattern,
                    'assets/wallpapers/default_wallpaper.png'),
              ),
              const SizedBox(height: 12),
              _buildOption(
                context,
                'App Wallpapers',
                'Choose from our curated collection',
                Icons.wallpaper_rounded,
                Colors.purple,
                () => _showPresets(context, ref),
              ),
              const SizedBox(height: 12),
              _buildOption(
                context,
                'My Photos',
                'Choose from your gallery',
                Icons.add_photo_alternate_rounded,
                Colors.orange,
                () => _pickFromGallery(ref),
              ),
              const SizedBox(height: 12),
              _buildOption(
                context,
                'No Wallpaper',
                'Use solid theme colors',
                Icons.not_interested_rounded,
                Colors.grey,
                () => ref
                    .read(chatSettingsProvider.notifier)
                    .setWallpaper(WallpaperType.none, null),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.2,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      ),
    );
  }

  Widget _buildCurrentPreview(
      ChatSettings settings, ThemeData theme, bool isDark) {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildWallpaperBackground(settings, isDark),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Message Preview',
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWallpaperBackground(ChatSettings settings, bool isDark) {
    if (settings.wallpaperType == WallpaperType.none) {
      return Container(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC));
    }

    if (settings.wallpaperType == WallpaperType.customPhoto &&
        settings.wallpaperPath != null) {
      return Image.file(File(settings.wallpaperPath!), fit: BoxFit.cover);
    }

    if (settings.wallpaperPath != null) {
      return Image.asset(settings.wallpaperPath!, fit: BoxFit.cover);
    }

    return Container(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC));
  }

  Widget _buildOption(BuildContext context, String title, String subtitle,
      IconData icon, Color color, VoidCallback onTap) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      tileColor: theme.cardColor.withValues(alpha: 0.5),
      leading: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7))),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    );
  }

  void _showPresets(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, -10),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('App Gallery',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5)),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Select a theme to transform your chat',
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                    fontSize: 14)),
            const SizedBox(height: 24),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.7,
                ),
                itemCount: appWallpaperPresets.length,
                itemBuilder: (context, index) {
                  final path = appWallpaperPresets[index];
                  final isCurrent =
                      ref.watch(chatSettingsProvider).wallpaperPath == path;

                  return GestureDetector(
                    onTap: () {
                      ref
                          .read(chatSettingsProvider.notifier)
                          .setWallpaper(WallpaperType.appPreset, path);
                      Navigator.pop(context);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        image: DecorationImage(
                            image: AssetImage(path), fit: BoxFit.cover),
                        border: Border.all(
                          color: isCurrent
                              ? Theme.of(context).colorScheme.primary
                              : Colors.white.withValues(alpha: 0.1),
                          width: isCurrent ? 3 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: isCurrent
                          ? const Align(
                              alignment: Alignment.topRight,
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircleAvatar(
                                  radius: 12,
                                  backgroundColor: Colors.white,
                                  child: Icon(Icons.check_circle_rounded,
                                      color: Colors.indigo, size: 24),
                                ),
                              ),
                            )
                          : null,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFromGallery(WidgetRef ref) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      ref
          .read(chatSettingsProvider.notifier)
          .setWallpaper(WallpaperType.customPhoto, image.path);
    }
  }
}


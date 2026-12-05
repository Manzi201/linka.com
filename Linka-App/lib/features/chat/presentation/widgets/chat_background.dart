import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_settings_provider.dart';

class ChatBackground extends ConsumerWidget {
  final Widget child;
  const ChatBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      children: [
        // 1. Base Gradient/Color
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF020617), // Deepest slate/black
                        const Color(0xFF0F172A)
                            .withValues(alpha: 0.9), // Slate 900
                        const Color(0xFF020617),
                      ]
                    : [
                        const Color(0xFFF8FAFC),
                        const Color(0xFFE2E8F0).withValues(alpha: 0.5),
                        const Color(0xFFF8FAFC),
                      ],
              ),
            ),
          ),
        ),

        // 2. Wallpaper Layer
        if (settings.wallpaperType != WallpaperType.none)
          Positioned.fill(
            child: _buildWallpaper(settings, isDark),
          ),

        // 3. Optional Overlay for readability
        if (settings.wallpaperType == WallpaperType.customPhoto)
          Positioned.fill(
            child: Container(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),

        // 4. Content
        child,
      ],
    );
  }

  Widget _buildWallpaper(ChatSettings settings, bool isDark) {
    if (settings.wallpaperType == WallpaperType.customPhoto &&
        settings.wallpaperPath != null) {
      return Image.file(
        File(settings.wallpaperPath!),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }

    if (settings.wallpaperPath != null) {
      return Image.asset(
        settings.wallpaperPath!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }

    // Default to a tiled doodle pattern for a more premium social feel
    return Opacity(
      opacity: isDark ? 0.15 : 0.18,
      child: Image.asset(
        'assets/wallpapers/default_wallpaper.png',
        repeat: ImageRepeat.repeat,
        fit:
            BoxFit.none, // Preserve original pattern size to prevent stretching
        scale: 2.0, // Adjust scale if needed for density
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}


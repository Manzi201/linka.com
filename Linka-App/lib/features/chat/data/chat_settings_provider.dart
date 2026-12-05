import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ChatThemeType { classic, modern, glass, vibrant, dark }

enum WallpaperType { defaultPattern, appPreset, customPhoto, none }

const List<String> appWallpaperPresets = [
  'assets/wallpapers/default_wallpaper.png',
  'assets/wallpapers/light_doodle.png',
  'assets/wallpapers/abstract_blue.png',
  'assets/wallpapers/jungle_forest.png',
  'assets/wallpapers/mountains.png',
  'assets/wallpapers/town.png',
  'assets/wallpapers/village.png',
];

class ChatSettings {
  final ChatThemeType themeType;
  final WallpaperType wallpaperType;
  final String? wallpaperPath;
  final Color? accentColor;
  final bool readReceipts;
  final bool typingIndicators;
  final bool lastSeen;
  final double fontSize;

  ChatSettings({
    this.themeType = ChatThemeType.classic,
    this.wallpaperType = WallpaperType.defaultPattern,
    this.wallpaperPath,
    this.accentColor,
    this.readReceipts = true,
    this.typingIndicators = true,
    this.lastSeen = true,
    this.fontSize = 14.0,
  });

  ChatSettings copyWith({
    ChatThemeType? themeType,
    WallpaperType? wallpaperType,
    String? wallpaperPath,
    Color? accentColor,
    bool? readReceipts,
    bool? typingIndicators,
    bool? lastSeen,
    double? fontSize,
  }) {
    return ChatSettings(
      themeType: themeType ?? this.themeType,
      wallpaperType: wallpaperType ?? this.wallpaperType,
      wallpaperPath: wallpaperPath ?? this.wallpaperPath,
      accentColor: accentColor ?? this.accentColor,
      readReceipts: readReceipts ?? this.readReceipts,
      typingIndicators: typingIndicators ?? this.typingIndicators,
      lastSeen: lastSeen ?? this.lastSeen,
      fontSize: fontSize ?? this.fontSize,
    );
  }
}

class ChatSettingsNotifier extends StateNotifier<ChatSettings> {
  ChatSettingsNotifier() : super(ChatSettings()) {
    _loadSettings();
  }

  static const _prefix = 'chat_settings_';

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      themeType: ChatThemeType.values[prefs.getInt('${_prefix}theme') ?? 0],
      wallpaperType:
          WallpaperType.values[prefs.getInt('${_prefix}wp_type') ?? 0],
      wallpaperPath: prefs.getString('${_prefix}wp_path'),
      readReceipts: prefs.getBool('${_prefix}read_receipts') ?? true,
      typingIndicators: prefs.getBool('${_prefix}typing_indicators') ?? true,
      lastSeen: prefs.getBool('${_prefix}last_seen') ?? true,
      fontSize: prefs.getDouble('${_prefix}font_size') ?? 14.0,
    );
  }

  Future<void> setTheme(ChatThemeType type) async {
    state = state.copyWith(themeType: type);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_prefix}theme', type.index);
  }

  Future<void> setWallpaper(WallpaperType type, String? path) async {
    state = state.copyWith(wallpaperType: type, wallpaperPath: path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_prefix}wp_type', type.index);
    if (path != null) {
      await prefs.setString('${_prefix}wp_path', path);
    } else {
      await prefs.remove('${_prefix}wp_path');
    }
  }

  Future<void> setReadReceipts(bool value) async {
    state = state.copyWith(readReceipts: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}read_receipts', value);
  }

  Future<void> setTypingIndicators(bool value) async {
    state = state.copyWith(typingIndicators: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}typing_indicators', value);
  }

  Future<void> setLastSeen(bool value) async {
    state = state.copyWith(lastSeen: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}last_seen', value);
  }

  Future<void> setFontSize(double size) async {
    state = state.copyWith(fontSize: size);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('${_prefix}font_size', size);
  }
}

final chatSettingsProvider =
    StateNotifierProvider<ChatSettingsNotifier, ChatSettings>((ref) {
  return ChatSettingsNotifier();
});


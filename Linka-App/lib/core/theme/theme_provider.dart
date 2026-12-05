import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Available accent colors for the user to choose from
class AccentColor {
  final String name;
  final Color color;
  const AccentColor({required this.name, required this.color});
}

const List<AccentColor> availableAccentColors = [
  AccentColor(name: 'Indigo', color: Color(0xFF6366F1)),
  AccentColor(name: 'Blue', color: Color(0xFF007AFF)),
  AccentColor(name: 'Pink', color: Color(0xFFFF008A)),
  AccentColor(name: 'Orange', color: Color(0xFFFF7A00)),
  AccentColor(name: 'Green', color: Color(0xFF10B981)),
  AccentColor(name: 'Red', color: Color(0xFFF43F5E)),
  AccentColor(name: 'Purple', color: Color(0xFF8B5CF6)),
  AccentColor(name: 'Teal', color: Color(0xFF14B8A6)),
  AccentColor(name: 'Cyan', color: Color(0xFF06B6D4)),
  AccentColor(name: 'Amber', color: Color(0xFFF59E0B)),
];

// Provider for the accent color
final accentColorProvider =
    StateNotifierProvider<AccentColorNotifier, Color>((ref) {
  return AccentColorNotifier();
});

class AccentColorNotifier extends StateNotifier<Color> {
  AccentColorNotifier() : super(const Color(0xFF6366F1)) {
    _loadColor();
  }

  static const _key = 'accent_color';

  Future<void> _loadColor() async {
    final prefs = await SharedPreferences.getInstance();
    final colorValue = prefs.getInt(_key);
    if (colorValue != null) {
      state = Color(colorValue);
    }
  }

  Future<void> setColor(Color color) async {
    state = color;
    final prefs = await SharedPreferences.getInstance();
    // ignore: deprecated_member_use
    await prefs.setInt(_key, color.value);
  }
}

// Provider for the theme mode
final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.dark) {
    _loadTheme();
  }

  static const _key = 'theme_mode';

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final modeIndex = prefs.getInt(_key);
    if (modeIndex != null &&
        modeIndex >= 0 &&
        modeIndex < ThemeMode.values.length) {
      state = ThemeMode.values[modeIndex];
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, mode.index);
  }

  void toggleTheme() {
    final newMode = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    setTheme(newMode);
  }
}

// Provider for the font family
final fontFamilyProvider =
    StateNotifierProvider<FontFamilyNotifier, String?>((ref) {
  return FontFamilyNotifier();
});

class FontFamilyNotifier extends StateNotifier<String?> {
  FontFamilyNotifier() : super(null) {
    _loadFont();
  }

  static const _key = 'font_family';

  Future<void> _loadFont() async {
    final prefs = await SharedPreferences.getInstance();
    final font = prefs.getString(_key);
    if (font != null) {
      state = font;
    }
  }

  Future<void> setFont(String? font) async {
    state = font;
    final prefs = await SharedPreferences.getInstance();
    if (font == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, font);
    }
  }
}

// Provider for the font size
final fontSizeProvider = StateNotifierProvider<FontSizeNotifier, double>((ref) {
  return FontSizeNotifier();
});

class FontSizeNotifier extends StateNotifier<double> {
  FontSizeNotifier() : super(12.0) {
    _loadSize();
  }

  static const _key = 'font_size';

  Future<void> _loadSize() async {
    final prefs = await SharedPreferences.getInstance();
    final size = prefs.getDouble(_key);
    if (size != null) {
      state = size;
    }
  }

  Future<void> setSize(double size) async {
    if (size < 10) size = 10;
    if (size > 24) size = 24;
    state = size;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_key, size);
  }
}

class LinkaThemes {
  static TextTheme _buildTextTheme(
      String? fontFamily, double baseSize, Color color) {
    // If no specific font is chosen, defer to the OEM system native font (e.g., Samsung Comic Sans)
    final resolvedFontFamily = (fontFamily == null || fontFamily.isEmpty) ? 'system-ui' : fontFamily;
    
    // Use standard typography adapted with the chosen font family
    final base = Typography.material2021().englishLike;

    return base.apply(
      fontFamily: resolvedFontFamily,
      bodyColor: color,
      displayColor: color,
      fontSizeDelta: baseSize - 14.0,
    );
  }

  static ThemeData lightTheme(
      Color accentColor, String? fontFamily, double fontSize) {
    final primary = accentColor;
    final resolvedFontFamily = (fontFamily == null || fontFamily.isEmpty) ? 'system-ui' : fontFamily;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: const Color(0xFFFF7A00),
        surface: Colors.white,
      ),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      textTheme: _buildTextTheme(resolvedFontFamily, fontSize, Colors.black),
      fontFamily: resolvedFontFamily,
      iconTheme: const IconThemeData(size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark, // Black icons for light mode
          statusBarBrightness: Brightness.light, // iOS
        ),
        titleTextStyle: TextStyle(
            fontFamily: resolvedFontFamily,
            color: Colors.black,
            fontSize: 16,
            fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: 0.1),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
                fontSize: 11, fontWeight: FontWeight.w900, color: primary);
          }
          return TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.black.withValues(alpha: 0.5));
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primary, size: 24);
          }
          return IconThemeData(
              color: Colors.black.withValues(alpha: 0.5), size: 24);
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: primary,
        unselectedItemColor: Colors.grey,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ThemeData darkTheme(
      Color accentColor, String? fontFamily, double fontSize) {
    final primary = accentColor;
    final resolvedFontFamily = (fontFamily == null || fontFamily.isEmpty) ? 'system-ui' : fontFamily;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: const Color(0xFFFF7A00),
        brightness: Brightness.dark,
        surface: const Color(0xFF10142B),
      ),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      scaffoldBackgroundColor: const Color(0xFF060817),
      textTheme: _buildTextTheme(resolvedFontFamily, fontSize, Colors.white),
      fontFamily: resolvedFontFamily,
      iconTheme: const IconThemeData(size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light, // White icons for dark mode
          statusBarBrightness: Brightness.dark, // iOS
        ),
        titleTextStyle: TextStyle(
            fontFamily: resolvedFontFamily,
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: 0.1),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
                fontSize: 11, fontWeight: FontWeight.w900, color: primary);
          }
          return TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.5));
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primary, size: 24);
          }
          return IconThemeData(
              color: Colors.white.withValues(alpha: 0.5), size: 24);
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF060817),
        selectedItemColor: primary,
        unselectedItemColor: Colors.grey,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      ),
    );
  }
}

class FastVerticalSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const FastVerticalSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Faster animation curve
    final fastAnimation = CurvedAnimation(
      parent: animation,
      curve: const Cubic(0.2, 1.0, 0.2, 1.0), // Extra fast feel
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.0, 1.0),
        end: Offset.zero,
      ).animate(fastAnimation),
      child: child,
    );
  }
}

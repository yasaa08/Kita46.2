import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';

class ArabicFontOption {
  final String key;
  final String name;
  final String subtitle;

  const ArabicFontOption({
    required this.key,
    required this.name,
    required this.subtitle,
  });
}

class ThemeColorPalette {
  final String key;
  final String name;
  final String description;
  final bool isBrand;

  // Triad combination (3 overlapping circles as seen in Material You)
  final Color primary;
  final Color secondary;
  final Color tertiary;

  // Dedicated background & surface colors for complete app transformation
  final Color darkBg;
  final Color darkSurface;
  final Color lightBg;
  final Color lightSurface;

  const ThemeColorPalette({
    required this.key,
    required this.name,
    required this.description,
    this.isBrand = false,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.darkBg,
    required this.darkSurface,
    required this.lightBg,
    required this.lightSurface,
  });
}

class AppSettings extends ChangeNotifier {
  static final AppSettings _instance = AppSettings._internal();
  factory AppSettings() => _instance;
  static AppSettings get instance => _instance;
  AppSettings._internal();

  static const List<ArabicFontOption> arabicFontOptions = [
    ArabicFontOption(
      key: 'LPMQ',
      name: 'Mushaf Standar Kemenag (LPMQ)',
      subtitle: 'Standar Indonesia, nyaman dibaca (Offline)',
    ),
    ArabicFontOption(
      key: 'Amiri',
      name: 'Amiri',
      subtitle: 'Naskh klasik, harakat sangat jelas',
    ),
    ArabicFontOption(
      key: 'Scheherazade New',
      name: 'Scheherazade New',
      subtitle: 'Gaya tradisional Timur Tengah',
    ),
    ArabicFontOption(
      key: 'Noto Naskh Arabic',
      name: 'Noto Naskh Arabic',
      subtitle: 'Desain modern, rapi & bersih',
    ),
    ArabicFontOption(
      key: 'Lateef',
      name: 'Lateef',
      subtitle: 'Gaya kaligrafi Naskh bersambung',
    ),
  ];

  // ── Palette presets (3 Bawaan Utama) ─────────────────────────────────────────
  static const ThemeColorPalette paletteGreenSage = ThemeColorPalette(
    key: 'kita_green',
    name: 'Green Sage',
    description: '',
    primary: Color(0xFFB2C8BA), // Sage Soft
    secondary: Color(0xFF88C9A1), // Soft container
    tertiary: Color(0xFFD4EBDC), // Pale surface tint
    darkBg: Color(0xFF131915),
    darkSurface: Color(0xFF1D2620),
    lightBg: Color(0xFFF4F8F5),
    lightSurface: Color(0xFFFFFFFF),
  );

  static const ThemeColorPalette paletteBiruSamudra = ThemeColorPalette(
    key: 'blue',
    name: 'Biru Samudra',
    description: '',
    primary: Color(0xFF82B1FF),
    secondary: Color(0xFFB0C8FA),
    tertiary: Color(0xFFD1E0FC),
    darkBg: Color(0xFF121620),
    darkSurface: Color(0xFF1A2130),
    lightBg: Color(0xFFF2F6FC),
    lightSurface: Color(0xFFFFFFFF),
  );

  static const ThemeColorPalette paletteMarunSenja = ThemeColorPalette(
    key: 'kita_maroon',
    name: 'Marun Senja',
    description: '',
    primary: Color(0xFFF28B82), // Soft crimson
    secondary: Color(0xFFFFB74D), // Golden amber
    tertiary: Color(0xFFFFD59E), // Warm beige
    darkBg: Color(0xFF1A1214),
    darkSurface: Color(0xFF261B1E),
    lightBg: Color(0xFFFAF4F5),
    lightSurface: Color(0xFFFFFFFF),
  );

  static const List<ThemeColorPalette> allPalettes = [
    paletteGreenSage,
    paletteBiruSamudra,
    paletteMarunSenja,
  ];

  static ThemeColorPalette getPaletteByKey(String key) {
    for (final p in allPalettes) {
      if (p.key == key) return p;
    }
    return paletteGreenSage;
  }

  // ── State variables ──────────────────────────────────────────────────────────
  double _arabicFontSize = 28.0;
  String _arabicFontFamily = 'LPMQ';
  bool _hapticEnabled = true;
  bool _showTranslation = true;
  bool _showLatin = true;
  bool _showTajwid = false;
  ThemeMode _themeMode = ThemeMode.dark;

  // Theme color settings
  String _themeColorKey = 'kita_green';
  int _customColorValue = 0xFF82B1FF;
  Color? _systemAccentColor;

  static const MethodChannel _systemThemeChannel =
      MethodChannel('com.kita462.quran/system_theme');

  // ── Getters ──────────────────────────────────────────────────────────────────
  double get arabicFontSize => _arabicFontSize;
  String get arabicFontFamily => _arabicFontFamily;
  bool get hapticEnabled => _hapticEnabled;
  bool get showTranslation => _showTranslation;
  bool get showLatin => _showLatin;
  bool get showTajwid => _showTajwid;
  ThemeMode get themeMode => _themeMode;
  String get themeColorKey => _themeColorKey;
  int get customColorValue => _customColorValue;
  Color? get systemAccentColor => _systemAccentColor;

  /// Returns true if the effective theme is dark (considering system setting).
  bool get isDarkMode {
    if (_themeMode == ThemeMode.system) {
      return SchedulerBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }

  /// Theme-matched background color that changes dynamically across the app.
  Color get bgColor {
    if (_themeColorKey == 'system' && _systemAccentColor != null) {
      return isDarkMode
          ? _calculateDarkBg(_systemAccentColor!)
          : _calculateLightBg(_systemAccentColor!);
    }
    if (_themeColorKey == 'custom') {
      final col = Color(_customColorValue);
      return isDarkMode ? _calculateDarkBg(col) : _calculateLightBg(col);
    }
    final palette = getPaletteByKey(_themeColorKey);
    return isDarkMode ? palette.darkBg : palette.lightBg;
  }

  /// Theme-matched card/surface color.
  Color get surfaceColor {
    if (_themeColorKey == 'system' && _systemAccentColor != null) {
      return isDarkMode
          ? _calculateDarkSurface(_systemAccentColor!)
          : Colors.white;
    }
    if (_themeColorKey == 'custom') {
      final col = Color(_customColorValue);
      return isDarkMode ? _calculateDarkSurface(col) : Colors.white;
    }
    final palette = getPaletteByKey(_themeColorKey);
    return isDarkMode ? palette.darkSurface : palette.lightSurface;
  }

  Color get textColor => isDarkMode ? Colors.white : const Color(0xFF16191F);

  /// Central dynamic accent color across the app (replacing static sageColor).
  Color get sageColor => activeAccentColor;

  /// Primary vibrant accent color
  Color get activeAccentColor {
    if (_themeColorKey == 'system') {
      if (_systemAccentColor != null) {
        return isDarkMode
            ? _adjustColorForDark(_systemAccentColor!)
            : _adjustColorForLight(_systemAccentColor!);
      }
      return isDarkMode ? const Color(0xFF88C9A1) : const Color(0xFF1B6B46);
    }
    if (_themeColorKey == 'custom') {
      final base = Color(_customColorValue);
      return isDarkMode ? _adjustColorForDark(base) : _adjustColorForLight(base);
    }
    final palette = getPaletteByKey(_themeColorKey);
    return isDarkMode ? palette.primary : _adjustColorForLight(palette.primary);
  }

  /// Secondary container color for badges, active chips, icon backgrounds.
  Color get containerColor {
    final accent = activeAccentColor;
    return isDarkMode
        ? accent.withOpacity(0.18)
        : accent.withOpacity(0.12);
  }

  /// Border color for containers & badges
  Color get containerBorderColor {
    final accent = activeAccentColor;
    return isDarkMode
        ? accent.withOpacity(0.28)
        : accent.withOpacity(0.20);
  }

  /// Seed color used for Flutter's ThemeData.colorScheme.fromSeed.
  Color get seedColor => activeAccentColor;

  /// Title of current active color palette
  String get activeColorName {
    if (_themeColorKey == 'system') return 'Sesuai Sistem (Material You)';
    if (_themeColorKey == 'custom') return 'Kustom Bebas';
    return getPaletteByKey(_themeColorKey).name;
  }

  // ── Color Generators ─────────────────────────────────────────────────────────
  static Color _adjustColorForDark(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness(hsl.lightness.clamp(0.65, 0.82)).withSaturation(hsl.saturation.clamp(0.5, 0.9)).toColor();
  }

  static Color _adjustColorForLight(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness(hsl.lightness.clamp(0.30, 0.45)).withSaturation(hsl.saturation.clamp(0.6, 0.95)).toColor();
  }

  static Color _calculateDarkBg(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.20).withLightness(0.08).toColor();
  }

  static Color _calculateDarkSurface(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.22).withLightness(0.13).toColor();
  }

  static Color _calculateLightBg(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.15).withLightness(0.97).toColor();
  }

  /// Generates the 3 overlapping circles colors for any palette or custom color
  static List<Color> getTriadColors(String key, {int? customCol, Color? sysCol}) {
    if (key == 'system') {
      final base = sysCol ?? const Color(0xFF88C9A1);
      final hsl = HSLColor.fromColor(base);
      return [
        base,
        hsl.withSaturation((hsl.saturation * 0.7).clamp(0.3, 0.8)).withLightness(0.80).toColor(),
        hsl.withSaturation((hsl.saturation * 0.4).clamp(0.2, 0.6)).withLightness(0.88).toColor(),
      ];
    }
    if (key == 'custom') {
      final base = Color(customCol ?? 0xFF82B1FF);
      final hsl = HSLColor.fromColor(base);
      return [
        base,
        hsl.withHue((hsl.hue + 25) % 360).withLightness(0.80).toColor(),
        hsl.withHue((hsl.hue + 50) % 360).withLightness(0.88).toColor(),
      ];
    }
    final p = getPaletteByKey(key);
    return [p.primary, p.secondary, p.tertiary];
  }

  // ── Load & Save ──────────────────────────────────────────────────────────────
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _arabicFontSize = prefs.getDouble('arabicFontSize') ?? 28.0;
    _arabicFontFamily = prefs.getString('arabicFontFamily') ?? 'LPMQ';
    _hapticEnabled = prefs.getBool('hapticEnabled') ?? true;
    _showTranslation = prefs.getBool('showTranslation') ?? true;
    _showLatin = prefs.getBool('showLatin') ?? true;
    _showTajwid = prefs.getBool('showTajwid') ?? false;

    final themeStr = prefs.getString('themeMode') ?? 'dark';
    _themeMode = themeStr == 'light' ? ThemeMode.light : ThemeMode.dark;

    final colorKey = prefs.getString('themeColorKey') ?? 'kita_green';
    _themeColorKey = (colorKey == 'system') ? 'kita_green' : colorKey;
    _customColorValue = prefs.getInt('customColorValue') ?? 0xFF82B1FF;

    _fetchSystemAccentColor();
    notifyListeners();
  }

  Future<void> _fetchSystemAccentColor() async {
    try {
      final int? colorInt =
          await _systemThemeChannel.invokeMethod<int>('getSystemAccentColor');
      if (colorInt != null && colorInt != 0) {
        _systemAccentColor = Color(colorInt);
        if (_themeColorKey == 'system') {
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[AppSettings] System accent channel error: $e');
    }
  }

  Future<void> setThemeColor({
    required String key,
    int? customColorValue,
  }) async {
    _themeColorKey = key;
    if (customColorValue != null) {
      _customColorValue = customColorValue;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeColorKey', _themeColorKey);
    await prefs.setInt('customColorValue', _customColorValue);

    if (key == 'system' && _systemAccentColor == null) {
      await _fetchSystemAccentColor();
    }

    notifyListeners();
  }

  Future<void> setArabicFontSize(double size) async {
    _arabicFontSize = size;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('arabicFontSize', size);
    notifyListeners();
  }

  Future<void> setArabicFontFamily(String font) async {
    _arabicFontFamily = font;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('arabicFontFamily', font);
    notifyListeners();
  }

  TextStyle getArabicStyle({
    double? fontSize,
    Color? color,
    FontWeight? fontWeight,
    double? height,
  }) {
    final baseStyle = TextStyle(
      fontSize: fontSize ?? _arabicFontSize,
      color: color,
      fontWeight: fontWeight,
      height: height,
    );

    return getStyleForFont(_arabicFontFamily, baseStyle: baseStyle);
  }

  static TextStyle getStyleForFont(
    String fontKey, {
    TextStyle? baseStyle,
  }) {
    switch (fontKey) {
      case 'Amiri':
        return GoogleFonts.amiri(textStyle: baseStyle);
      case 'Scheherazade New':
        return GoogleFonts.scheherazadeNew(textStyle: baseStyle);
      case 'Noto Naskh Arabic':
        return GoogleFonts.notoNaskhArabic(textStyle: baseStyle);
      case 'Lateef':
        return GoogleFonts.lateef(textStyle: baseStyle);
      case 'LPMQ':
      default:
        return (baseStyle ?? const TextStyle()).copyWith(fontFamily: 'LPMQ');
    }
  }

  Future<void> setHaptic(bool value) async {
    _hapticEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hapticEnabled', value);
    notifyListeners();
  }

  Future<void> setShowTranslation(bool value) async {
    _showTranslation = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showTranslation', value);
    notifyListeners();
  }

  Future<void> setShowLatin(bool value) async {
    _showLatin = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showLatin', value);
    notifyListeners();
  }

  Future<void> setShowTajwid(bool value) async {
    _showTajwid = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showTajwid', value);
    notifyListeners();
  }

  Future<String?> getLastSearch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('lastSearch');
  }

  Future<void> setLastSearch(String query) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastSearch', query);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode == ThemeMode.light ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _themeMode == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
  }
}

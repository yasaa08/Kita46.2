import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layanan terpusat untuk seluruh umpan balik haptik di Saka.
/// Semua getaran wajib melewati [AppHaptics] agar tidak ada getaran yang bocor
/// ketika pengguna menonaktifkan sakelar Umpan Balik Haptik.
class AppHaptics {
  AppHaptics._();

  static const String prefKey = 'haptic_enabled';
  static const String _legacyPrefKey = 'hapticEnabled';

  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(true);

  static bool get isEnabled => enabledNotifier.value;

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(prefKey) ?? prefs.getBool(_legacyPrefKey);
      enabledNotifier.value = saved ?? true;
    } catch (_) {
      enabledNotifier.value = true;
    }
  }

  /// Mengubah status haptik dan menyimpannya ke SharedPreferences.
  /// Saat diubah dari mati ke hidup, memicu 1x lightImpact sebagai konfirmasi langsung.
  static Future<void> setEnabled(bool enabled) async {
    final wasEnabled = enabledNotifier.value;
    enabledNotifier.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, enabled);
      await prefs.setBool(_legacyPrefKey, enabled);
    } catch (_) {}

    if (!wasEnabled && enabled) {
      HapticFeedback.lightImpact();
    }
  }

  static void light() {
    if (!enabledNotifier.value) return;
    HapticFeedback.lightImpact();
  }

  static void medium() {
    if (!enabledNotifier.value) return;
    HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (!enabledNotifier.value) return;
    HapticFeedback.heavyImpact();
  }

  static void selection() {
    if (!enabledNotifier.value) return;
    HapticFeedback.selectionClick();
  }

  static void vibrate() {
    if (!enabledNotifier.value) return;
    HapticFeedback.vibrate();
  }
}

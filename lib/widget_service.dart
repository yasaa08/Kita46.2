import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'murottal_audio_service.dart';

/// Entry point background untuk menangani tombol Play/Pause langsung dari
/// Home Screen Widget tanpa perlu membuka tampilan UI aplikasi.
@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  final action = WidgetService.parseWidgetAction(uri);
  if (action == 'toggle_play') {
    final audioService = MurottalAudioService();
    final isNowPlaying = await audioService.togglePlayPauseFromWidget();
    await WidgetService.updateMurottalWidget(
      surahName: audioService.currentSurahName,
      surahNumber: audioService.currentSurahNumber,
      isPlaying: isNowPlaying,
      qariName: audioService.selectedQari.name,
      qariId: audioService.selectedQari.id,
    );
  }
}

class WidgetService {
  static const _widgetName = 'KitaWidget';

  /// Notifier live untuk sinkronisasi instan kartu Dzikir PR 13 di Beranda
  /// (baik saat login maupun Mode Tamu).
  static final ValueNotifier<Map<String, dynamic>?> lastPr13Notifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  /// Format seragam untuk Beranda & Widget: "PR 1 Count 9" (jika count > 0),
  /// atau "Mulai dzikir" jika belum ada hitungan aktif.
  static String formatPr13Summary(String rawTitle, int count) {
    if (count <= 0 || rawTitle.trim().isEmpty || rawTitle.trim() == '-') {
      return 'Mulai Dzikir';
    }
    final normalized = normalizePr13Title(rawTitle);
    return '$normalized Count $count';
  }

  static String normalizePr13Title(String rawTitle) {
    return rawTitle.trim().replaceFirstMapped(
      RegExp(r'^PR[-\s]+(\d+)', caseSensitive: false),
      (m) => 'PR ${m.group(1)}',
    );
  }

  // Keys untuk state audio terakhir (agar widget bisa langsung play di background)
  static const String keyLastSurahNumber = 'last_surah_number';
  static const String keyLastSurahName = 'last_surah_name';
  static const String keyLastAyahNumber = 'last_ayah_number';
  static const String keyLastQariId = 'last_qari_id';
  static const String keyLastQariName = 'last_qari_name';
  static const String keyLastAudioUrl = 'last_audio_url';
  static const String keyLastLocalFilePath = 'last_local_file_path';

  /// Daftarkan callback interaktivitas background HomeWidget.
  static Future<void> registerBackgroundCallback() async {
    try {
      await HomeWidget.registerInteractivityCallback(
        homeWidgetBackgroundCallback,
      );
    } catch (_) {}
  }

  /// Ekstrak aksi dari URI deep link widget secara konsisten.
  /// Mendukung format baru (`kita462://widget/surah`, `kita462://widget/pr13`,
  /// `kita462://widget/murottal`, `kita462://widget/toggle_play`)
  /// maupun format lama (`kita462://quran`, `kita462://murottal_toggle`).
  static String parseWidgetAction(Uri? uri) {
    if (uri == null) return '';

    String raw = '';
    if (uri.pathSegments.isNotEmpty) {
      raw = uri.pathSegments.last.trim().toLowerCase();
    } else if (uri.host.isNotEmpty) {
      raw = uri.host.trim().toLowerCase();
    } else {
      raw = uri
          .toString()
          .replaceFirst('kita462://', '')
          .replaceFirst('kita462:', '')
          .replaceAll('/', '')
          .trim()
          .toLowerCase();
    }

    switch (raw) {
      case 'quran':
      case 'surah':
        return 'surah';
      case 'pr13':
        return 'pr13';
      case 'murottal':
        return 'murottal';
      case 'toggle_play':
      case 'murottal_toggle':
        return 'toggle_play';
      default:
        return raw;
    }
  }

  static Future<void> updateWidget({
    String? surahName,
    String? surahNumber,
    String? ayahNumber,
    String? prTitle,
    String? prCount,
    String? prDate,
    String? prDisplay,
    bool? prHasActivity,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (surahName != null) {
        await HomeWidget.saveWidgetData('widget_surah', surahName);
        await prefs.setString('widget_surah', surahName);
      }
      if (surahNumber != null) {
        await HomeWidget.saveWidgetData('widget_surah_number', surahNumber);
        await prefs.setString('widget_surah_number', surahNumber);
      }
      if (ayahNumber != null) {
        await HomeWidget.saveWidgetData('widget_ayah', ayahNumber);
        await prefs.setString('widget_ayah', ayahNumber);
      }
      if (prTitle != null) {
        final normalizedTitle = normalizePr13Title(prTitle);
        await HomeWidget.saveWidgetData('widget_pr_title', normalizedTitle);
        await prefs.setString('widget_pr_title', normalizedTitle);
      }
      if (prCount != null) {
        await HomeWidget.saveWidgetData('widget_pr_count', prCount);
        await prefs.setString('widget_pr_count', prCount);
      }
      if (prDate != null) {
        await HomeWidget.saveWidgetData('widget_pr_date', prDate);
        await prefs.setString('widget_pr_date', prDate);
      }
      if (prDisplay != null) {
        await HomeWidget.saveWidgetData('widget_pr_display', prDisplay);
        await prefs.setString('widget_pr_display', prDisplay);
      }
      if (prHasActivity != null) {
        await HomeWidget.saveWidgetData(
          'widget_pr_has_activity',
          prHasActivity ? 'true' : 'false',
        );
        await prefs.setBool('widget_pr_has_activity', prHasActivity);
      }
      if (prTitle != null && prCount != null && prDisplay == null) {
        lastPr13Notifier.value = {
          'title': prTitle,
          'count': int.tryParse(prCount) ?? 0,
          'date': prDate ?? '',
        };
      }
      await HomeWidget.updateWidget(
        iOSName: _widgetName,
        qualifiedAndroidName: 'com.example.kita_46_2.KitaWidgetProvider',
      );
    } catch (_) {}
  }

  static Future<void> updateStreakData({
    required int streakCount,
    required String streakMessage,
  }) async {
    try {
      await HomeWidget.saveWidgetData(
        'widget_streak_count',
        streakCount.toString(),
      );
      await HomeWidget.saveWidgetData('widget_streak_message', streakMessage);
      await HomeWidget.updateWidget(
        iOSName: _widgetName,
        qualifiedAndroidName: 'com.example.kita_46_2.KitaWidgetProvider',
      );
    } catch (_) {}
  }

  static Future<void> updateMurottalWidget({
    required String surahName,
    required int surahNumber,
    required bool isPlaying,
    required String qariName,
    String? qariId,
  }) async {
    try {
      await HomeWidget.saveWidgetData('widget_murottal_surah', surahName);
      await HomeWidget.saveWidgetData(
        'widget_murottal_surah_num',
        surahNumber.toString(),
      );
      await HomeWidget.saveWidgetData(
        'widget_murottal_is_playing',
        isPlaying ? 'true' : 'false',
      );
      await HomeWidget.saveWidgetData('widget_murottal_qari', qariName);
      if (qariId != null && qariId.isNotEmpty) {
        await HomeWidget.saveWidgetData('widget_murottal_qari_id', qariId);
      }
      await HomeWidget.updateWidget(
        iOSName: 'KitaVinylWidget',
        qualifiedAndroidName: 'com.example.kita_46_2.KitaVinylWidgetProvider',
      );
    } catch (_) {}
  }

  /// Simpan snapshot audio murottal terakhir ke HomeWidget dan SharedPreferences
  /// agar widget bisa langsung memutar audio di background tanpa memuat ulang UI.
  static Future<void> saveLastAudioState({
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    required String qariId,
    required String qariName,
    required String audioUrl,
    String? localFilePath,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setInt(keyLastSurahNumber, surahNumber),
        prefs.setString(keyLastSurahName, surahName),
        prefs.setInt(keyLastAyahNumber, ayahNumber),
        prefs.setString(keyLastQariId, qariId),
        prefs.setString(keyLastQariName, qariName),
        prefs.setString(keyLastAudioUrl, audioUrl),
        prefs.setString(keyLastLocalFilePath, localFilePath ?? ''),
      ]);
      await HomeWidget.saveWidgetData(
        keyLastSurahNumber,
        surahNumber.toString(),
      );
      await HomeWidget.saveWidgetData(keyLastSurahName, surahName);
      await HomeWidget.saveWidgetData(
        keyLastAyahNumber,
        ayahNumber.toString(),
      );
      await HomeWidget.saveWidgetData(keyLastQariId, qariId);
      await HomeWidget.saveWidgetData(keyLastQariName, qariName);
      await HomeWidget.saveWidgetData(keyLastAudioUrl, audioUrl);
      await HomeWidget.saveWidgetData(
        keyLastLocalFilePath,
        localFilePath ?? '',
      );
    } catch (_) {}
  }

  /// Baca snapshot audio murottal terakhir dari HomeWidget / SharedPreferences.
  static Future<Map<String, dynamic>> getLastAudioState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hwSurahNum = await HomeWidget.getWidgetData<String>(
        keyLastSurahNumber,
      );
      final hwSurahName = await HomeWidget.getWidgetData<String>(
        keyLastSurahName,
      );
      final hwAyahNum = await HomeWidget.getWidgetData<String>(
        keyLastAyahNumber,
      );
      final hwQariId = await HomeWidget.getWidgetData<String>(keyLastQariId);
      final hwQariName = await HomeWidget.getWidgetData<String>(
        keyLastQariName,
      );
      final hwAudioUrl = await HomeWidget.getWidgetData<String>(
        keyLastAudioUrl,
      );
      final hwLocalPath = await HomeWidget.getWidgetData<String>(
        keyLastLocalFilePath,
      );

      final surahNumber =
          int.tryParse(hwSurahNum ?? '') ?? prefs.getInt(keyLastSurahNumber) ?? 1;
      final surahName = (hwSurahName != null && hwSurahName.isNotEmpty)
          ? hwSurahName
          : (prefs.getString(keyLastSurahName) ?? 'Al-Fatihah');
      final ayahNumber =
          int.tryParse(hwAyahNum ?? '') ?? prefs.getInt(keyLastAyahNumber) ?? 1;
      final qariId = (hwQariId != null && hwQariId.isNotEmpty)
          ? hwQariId
          : (prefs.getString(keyLastQariId) ?? 'alafasy');
      final qariName = (hwQariName != null && hwQariName.isNotEmpty)
          ? hwQariName
          : (prefs.getString(keyLastQariName) ?? 'Mishary Rashid Alafasy');
      final audioUrl = (hwAudioUrl != null && hwAudioUrl.isNotEmpty)
          ? hwAudioUrl
          : (prefs.getString(keyLastAudioUrl) ?? '');
      final localFilePath = (hwLocalPath != null && hwLocalPath.isNotEmpty)
          ? hwLocalPath
          : (prefs.getString(keyLastLocalFilePath) ?? '');

      return {
        'surahNumber': surahNumber > 0 ? surahNumber : 1,
        'surahName': surahName,
        'ayahNumber': ayahNumber > 0 ? ayahNumber : 1,
        'qariId': qariId,
        'qariName': qariName,
        'audioUrl': audioUrl,
        'localFilePath': localFilePath,
      };
    } catch (_) {
      return {
        'surahNumber': 1,
        'surahName': 'Al-Fatihah',
        'ayahNumber': 1,
        'qariId': 'alafasy',
        'qariName': 'Mishary Rashid Alafasy',
        'audioUrl': '',
        'localFilePath': '',
      };
    }
  }

  static String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<void> refreshFromFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!doc.exists) return;
      final data = doc.data()!;

      final surahRaw = data['last_read_surah'];
      String? surahName;
      String? surahNumber;
      String? ayahNumber;
      if (surahRaw is Map) {
        surahName = surahRaw['name']?.toString();
        surahNumber = surahRaw['number']?.toString();
        ayahNumber = surahRaw['ayah']?.toString();
      }

      final today = _todayStr();
      final prDate = data['last_pr13_date']?.toString();
      String? prTitle;
      String? prCount;
      if (prDate == today) {
        prTitle = data['last_pr13_title']?.toString();
        prCount = data['last_pr13_count']?.toString();
      }

      await updateWidget(
        surahName: surahName,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        prTitle: prTitle,
        prCount: prCount,
        prDate: prDate,
      );
    } catch (_) {}
  }

  /// Read the last-read surah data from widget SharedPreferences.
  /// Used for widget click -> navigate to correct surah without Firestore query.
  static Future<Map<String, dynamic>?> getLastReadSurah() async {
    try {
      String? surahName = await HomeWidget.getWidgetData<String>('widget_surah');
      String? surahNumStr =
          await HomeWidget.getWidgetData<String>('widget_surah_number');
      String? ayahStr = await HomeWidget.getWidgetData<String>('widget_ayah');

      if (surahName == null || surahName.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        surahName = prefs.getString('widget_surah');
        surahNumStr ??= prefs.getString('widget_surah_number');
        ayahStr ??= prefs.getString('widget_ayah');
      }

      if (surahName == null || surahName.isEmpty) return null;
      return {
        'name': surahName,
        'number': int.tryParse(surahNumStr ?? '0') ?? 0,
        'ayah': int.tryParse(ayahStr ?? '0') ?? 0,
      };
    } catch (_) {
      return null;
    }
  }

  /// Baca riwayat PR 13 terakhir dari HomeWidget / SharedPreferences.
  static Future<Map<String, dynamic>?> getLastPr13() async {
    try {
      String? title = await HomeWidget.getWidgetData<String>('widget_pr_title');
      String? countStr =
          await HomeWidget.getWidgetData<String>('widget_pr_count');
      String? dateStr = await HomeWidget.getWidgetData<String>('widget_pr_date');

      if (title == null || title.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        title = prefs.getString('widget_pr_title');
        countStr ??= prefs.getString('widget_pr_count');
        dateStr ??= prefs.getString('widget_pr_date');
      }

      if (title == null || title.isEmpty) return null;
      final isToday = dateStr == null || dateStr.isEmpty || dateStr == _todayStr();
      return {
        'title': title,
        'count': isToday ? (int.tryParse(countStr ?? '0') ?? 0) : 0,
        'date': dateStr ?? '',
      };
    } catch (_) {
      return null;
    }
  }

  /// Check if the app was launched from a widget click.
  /// Returns the URI (e.g., 'kita462://widget/surah' or 'kita462://widget/pr13') or null.
  static Future<Uri?> getWidgetClickUri() async {
    try {
      final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      return uri;
    } catch (_) {
      return null;
    }
  }

  /// Stream of widget click events when app is already running.
  static Stream<Uri?> get widgetClicked => HomeWidget.widgetClicked;
}

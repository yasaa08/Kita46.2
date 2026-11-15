import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'prayer_time_service.dart';

class PrayerNotificationService extends ChangeNotifier {
  static final PrayerNotificationService _instance =
      PrayerNotificationService._internal();

  factory PrayerNotificationService() {
    return _instance;
  }

  PrayerNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _notificationsEnabled = false;
  bool _isPromptDismissed = false;
  int _reminderMinutesBefore = 10;
  final Map<String, bool> _enabledPrayers = {
    'Subuh': true,
    'Dzuhur': true,
    'Ashar': true,
    'Maghrib': true,
    'Isya': true,
  };

  bool get isInitialized => _isInitialized;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get isPromptDismissed => _isPromptDismissed;
  bool get showAdzanPrompt => !_notificationsEnabled && !_isPromptDismissed;
  int get reminderMinutesBefore => _reminderMinutesBefore;
  Map<String, bool> get enabledPrayers => _enabledPrayers;

  static const String _channelId = 'prayer_reminders_channel';
  static const String _channelName = 'Pengingat Waktu Sholat';
  static const String _channelDescription =
      'Notifikasi jadwal dan pengingat waktu sholat';

  /// Inisialisasi plugin notifikasi dan timezone database
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      tz.initializeTimeZones();
      _updateLocalTimeZone();

      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/launcher_icon');

      const DarwinInitializationSettings darwinSettings =
          DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _notificationsPlugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) {
          debugPrint('[Notification] Tapped payload: ${details.payload}');
        },
      );

      // Buat Android Notification Channel
      if (Platform.isAndroid) {
        const AndroidNotificationChannel channel = AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        );

        await _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      }

      await loadSettings();
      _isInitialized = true;

      if (_notificationsEnabled) {
        await rescheduleAllPrayerNotifications();
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] init error: $e');
    }
  }

  void _updateLocalTimeZone() {
    try {
      final gmtOffset = PrayerTimeService().selectedCity.gmtOffset;
      String tzName = 'Asia/Jakarta';
      if (gmtOffset == 8) tzName = 'Asia/Makassar';
      if (gmtOffset == 9) tzName = 'Asia/Jayapura';
      tz.setLocalLocation(tz.getLocation(tzName));
    } catch (e) {
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
      } catch (_) {}
    }
  }

  /// Meminta izin notifikasi dari sistem operasi (Android 13+ dan iOS)
  Future<bool> requestNotificationPermission() async {
    bool granted = false;
    try {
      if (Platform.isAndroid) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final res = await androidImpl?.requestNotificationsPermission();
        granted = res ?? false;
      } else if (Platform.isIOS) {
        final iosImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>();
        final res = await iosImpl?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        granted = res ?? false;
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] permission request error: $e');
    }
    return granted;
  }

  /// Aktifkan notifikasi dari prompt onboarding banner
  Future<bool> enableFromPrompt() async {
    final granted = await requestNotificationPermission();
    _notificationsEnabled = true;
    _isPromptDismissed = true;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', true);
    await prefs.setBool('adzan_prompt_dismissed', true);

    await rescheduleAllPrayerNotifications();
    notifyListeners();
    return granted;
  }

  /// Tutup banner prompt agar tidak muncul lagi
  Future<void> dismissPrompt() async {
    _isPromptDismissed = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adzan_prompt_dismissed', true);
    notifyListeners();
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? false;
    _isPromptDismissed = prefs.getBool('adzan_prompt_dismissed') ?? false;
    _reminderMinutesBefore = prefs.getInt('reminderMinutesBefore') ?? 10;

    for (String prayer in _enabledPrayers.keys) {
      _enabledPrayers[prayer] = prefs.getBool('prayer_$prayer') ?? true;
    }
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', value);

    if (value) {
      await requestNotificationPermission();
      await rescheduleAllPrayerNotifications();
    } else {
      await _notificationsPlugin.cancelAll();
    }
    notifyListeners();
  }

  Future<void> setReminderMinutes(int minutes) async {
    _reminderMinutesBefore = minutes;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('reminderMinutesBefore', minutes);
    if (_notificationsEnabled) {
      await rescheduleAllPrayerNotifications();
    }
    notifyListeners();
  }

  Future<void> setPrayerEnabled(String prayer, bool enabled) async {
    if (_enabledPrayers.containsKey(prayer)) {
      _enabledPrayers[prayer] = enabled;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('prayer_$prayer', enabled);
      if (_notificationsEnabled) {
        await rescheduleAllPrayerNotifications();
      }
      notifyListeners();
    }
  }

  /// Menjadwalkan pengingat waktu sholat untuk 7 hari ke depan secara presisi
  Future<void> rescheduleAllPrayerNotifications() async {
    if (!_notificationsEnabled) {
      await _notificationsPlugin.cancelAll();
      return;
    }

    try {
      await _notificationsPlugin.cancelAll();
      _updateLocalTimeZone();

      final prayerService = PrayerTimeService();
      final cityName = prayerService.selectedCity.name;
      final now = DateTime.now();

      const prayerKeys = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/launcher_icon',
        playSound: true,
        enableVibration: true,
      );

      const DarwinNotificationDetails darwinDetails =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final targetDate = now.add(Duration(days: dayOffset));
        final times = prayerService.getPrayerTimes(targetDate);

        for (int pIndex = 0; pIndex < prayerKeys.length; pIndex++) {
          final prayerName = prayerKeys[pIndex];
          final isEnabled = _enabledPrayers[prayerName] ?? true;
          if (!isEnabled) continue;

          final timeStr = times[prayerName];
          if (timeStr == null) continue;

          final parts = timeStr.split(':');
          if (parts.length != 2) continue;

          final hour = int.tryParse(parts[0]);
          final minute = int.tryParse(parts[1]);
          if (hour == null || minute == null) continue;

          var scheduledTime = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            hour,
            minute,
          );

          if (_reminderMinutesBefore > 0) {
            scheduledTime = scheduledTime
                .subtract(Duration(minutes: _reminderMinutesBefore));
          }

          // Hanya jadwalkan jika waktu target masih di masa depan
          if (scheduledTime.isAfter(now)) {
            final notifId = (dayOffset * 10) + pIndex;
            final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);

            final title = _reminderMinutesBefore > 0
                ? 'Waktu $prayerName Segera Tiba'
                : 'Waktu Sholat $prayerName';

            final body = _reminderMinutesBefore > 0
                ? '$_reminderMinutesBefore menit lagi menuju waktu sholat $prayerName ($timeStr) untuk wilayah $cityName'
                : 'Telah masuk waktu sholat $prayerName ($timeStr) untuk wilayah $cityName';

            await _notificationsPlugin.zonedSchedule(
              id: notifId,
              title: title,
              body: body,
              scheduledDate: tzScheduled,
              notificationDetails: platformDetails,
              androidScheduleMode:
                  AndroidScheduleMode.exactAllowWhileIdle,
            );
          }
        }
      }
      debugPrint('[PrayerNotificationService] Successfully rescheduled 7-day prayer reminders');
    } catch (e) {
      debugPrint('[PrayerNotificationService] reschedule error: $e');
    }
  }

  /// Menampilkan notifikasi uji coba langsung untuk memastikan izin dan suara berjalan normal
  Future<void> showTestNotification() async {
    try {
      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/launcher_icon',
      );

      const NotificationDetails details =
          NotificationDetails(android: androidDetails);

      await _notificationsPlugin.show(
        id: 9999,
        title: 'Pengingat Sholat Aktif',
        body: 'Notifikasi pengingat waktu sholat Kita 46.2 berhasil diaktifkan.',
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('[PrayerNotificationService] showTestNotification error: $e');
    }
  }
}

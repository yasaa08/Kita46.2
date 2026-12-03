import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
  bool _isLocationListenerAttached = false;
  bool _isRescheduling = false;
  bool _rescheduleQueued = false;
  String? _lastScheduledLocationKey;
  final Map<String, bool> _enabledPrayers = {
    'Subuh': true,
    'Dzuhur': true,
    'Ashar': true,
    'Maghrib': true,
    'Isya': true,
  };

  /// Rentang penjadwalan otomatis ke depan (10 hari × 5 waktu = maks 50 notifikasi,
  /// aman di bawah batas iOS 64 & Android 500).
  static const int _scheduleHorizonDays = 10;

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
  static const int dailyMorningReminderId = 5001;
  static const int dailyAfternoonReminderId = 5002;
  static const int testNotificationId = 9998;
  static const MethodChannel _alarmPermChannel =
      MethodChannel('com.kita462.quran/alarm_permissions');

  String _locationKeyFor(CityPrayerData city) {
    return '${city.name}|${city.lat.toStringAsFixed(4)}|'
        '${city.lng.toStringAsFixed(4)}|${city.gmtOffset}';
  }

  void _onHomeLocationChanged() {
    if (!_isInitialized || !_notificationsEnabled) return;
    final currentKey = _locationKeyFor(PrayerTimeService().selectedCity);
    if (currentKey == _lastScheduledLocationKey) return;
    debugPrint(
      '[PrayerNotificationService] Lokasi Home berubah ($currentKey), menjadwalkan ulang...',
    );
    rescheduleAllPrayerNotifications();
  }

  /// Inisialisasi plugin notifikasi, timezone database, dan sinkronisasi lokasi Home
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Pastikan lokasi aktif pengguna di Home sudah dimuat sebelum penjadwalan
      await PrayerTimeService().init();

      tz.initializeTimeZones();
      _updateLocalTimeZone();

      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@drawable/ic_notification');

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
          importance: Importance.max,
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

      if (!_isLocationListenerAttached) {
        PrayerTimeService().addListener(_onHomeLocationChanged);
        _isLocationListenerAttached = true;
      }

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

  /// Menjadwalkan pengingat 5 waktu sholat untuk 10 hari ke depan secara presisi
  /// mengikuti lokasi aktif yang dipilih pengguna di halaman Home.
  Future<void> rescheduleAllPrayerNotifications() async {
    if (_isRescheduling) {
      _rescheduleQueued = true;
      return;
    }

    if (!_notificationsEnabled) {
      await _notificationsPlugin.cancelAll();
      _lastScheduledLocationKey = null;
      return;
    }

    _isRescheduling = true;
    try {
      await _notificationsPlugin.cancelAll();
      _updateLocalTimeZone();

      final prayerService = PrayerTimeService();
      final activeCity = prayerService.selectedCity;
      final cityName = activeCity.name;
      final tzNow = tz.TZDateTime.now(tz.local);

      const prayerKeys = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        icon: '@drawable/ic_notification',
        color: Color(0xFFB2C8BA),
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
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

      final canExact = await canScheduleExactAlarms();
      var scheduleMode = canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      int scheduledCount = 0;

      for (int dayOffset = 0; dayOffset < _scheduleHorizonDays; dayOffset++) {
        final tzTargetDay = tzNow.add(Duration(days: dayOffset));
        final calcDate = DateTime(
          tzTargetDay.year,
          tzTargetDay.month,
          tzTargetDay.day,
        );
        final times = prayerService.getPrayerTimes(calcDate);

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

          var tzScheduled = tz.TZDateTime(
            tz.local,
            tzTargetDay.year,
            tzTargetDay.month,
            tzTargetDay.day,
            hour,
            minute,
          );

          if (_reminderMinutesBefore > 0) {
            tzScheduled = tzScheduled
                .subtract(Duration(minutes: _reminderMinutesBefore));
          }

          // Hanya jadwalkan jika waktu target masih di masa depan
          if (!tzScheduled.isAfter(tzNow)) continue;

          final notifId = (dayOffset * 10) + pIndex;

          final title = _reminderMinutesBefore > 0
              ? 'Waktu $prayerName Segera Tiba'
              : 'Waktu Sholat $prayerName';

          final body = _reminderMinutesBefore > 0
              ? '$_reminderMinutesBefore menit lagi menuju waktu sholat $prayerName ($timeStr) untuk wilayah $cityName'
              : 'Telah masuk waktu sholat $prayerName ($timeStr) untuk wilayah $cityName';

          try {
            await _notificationsPlugin.zonedSchedule(
              id: notifId,
              title: title,
              body: body,
              scheduledDate: tzScheduled,
              notificationDetails: platformDetails,
              androidScheduleMode: scheduleMode,
            );
            scheduledCount++;
          } catch (e) {
            if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
              debugPrint(
                '[PrayerNotificationService] exactAllowWhileIdle gagal ($e), fallback ke inexactAllowWhileIdle',
              );
              scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
              await _notificationsPlugin.zonedSchedule(
                id: notifId,
                title: title,
                body: body,
                scheduledDate: tzScheduled,
                notificationDetails: platformDetails,
                androidScheduleMode: scheduleMode,
              );
              scheduledCount++;
            } else {
              rethrow;
            }
          }
        }
      }

      // Jadwalkan juga 2 pengingat harian berulang (03:00 WIB & 15:00 WIB)
      // untuk baca Al-Qur'an & Dzikir PR 13 (ID terpisah: 5001 & 5002)
      await _scheduleDailyIbadahReminders(
        platformDetails: platformDetails,
        scheduleMode: scheduleMode,
      );

      _lastScheduledLocationKey = _locationKeyFor(activeCity);
      debugPrint(
        '[PrayerNotificationService] Berhasil menjadwalkan $scheduledCount notifikasi ($_scheduleHorizonDays hari) + 2 pengingat harian WIB untuk $cityName (${activeCity.lat}, ${activeCity.lng})',
      );
    } catch (e) {
      debugPrint('[PrayerNotificationService] reschedule error: $e');
    } finally {
      _isRescheduling = false;
      if (_rescheduleQueued) {
        _rescheduleQueued = false;
        rescheduleAllPrayerNotifications();
      }
    }
  }

  /// Jadwalkan 2 notifikasi harian berulang pada pukul 03:00 WIB & 15:00 WIB
  /// untuk pengingat baca Al-Qur'an dan Dzikir PR 13 (pagi & sore).
  Future<void> _scheduleDailyIbadahReminders({
    required NotificationDetails platformDetails,
    required AndroidScheduleMode scheduleMode,
  }) async {
    try {
      final wibLoc = tz.getLocation('Asia/Jakarta');
      final nowWib = tz.TZDateTime.now(wibLoc);

      tz.TZDateTime nextOccurrence(int hour, int minute) {
        var target = tz.TZDateTime(
          wibLoc,
          nowWib.year,
          nowWib.month,
          nowWib.day,
          hour,
          minute,
        );
        if (!target.isAfter(nowWib)) {
          target = target.add(const Duration(days: 1));
        }
        return target;
      }

      final reminders = <({int id, int hour, String title, String body})>[
        (
          id: dailyMorningReminderId,
          hour: 3,
          title: 'Sepertiga Malam & Dzikir Pagi',
          body:
              "Saatnya bangun, membaca Al-Qur'an, dan memulai Dzikir PR 13 pagi.",
        ),
        (
          id: dailyAfternoonReminderId,
          hour: 15,
          title: "Al-Qur'an & Dzikir PR 13 Sore",
          body:
              "Waktunya membaca Al-Qur'an dan melanjutkan Dzikir PR 13 sore (termasuk PR 9 sore).",
        ),
      ];

      for (final item in reminders) {
        final scheduled = nextOccurrence(item.hour, 0);
        try {
          await _notificationsPlugin.zonedSchedule(
            id: item.id,
            title: item.title,
            body: item.body,
            scheduledDate: scheduled,
            notificationDetails: platformDetails,
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
          );
        } catch (e) {
          if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
            await _notificationsPlugin.zonedSchedule(
              id: item.id,
              title: item.title,
              body: item.body,
              scheduledDate: scheduled,
              notificationDetails: platformDetails,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              matchDateTimeComponents: DateTimeComponents.time,
            );
          } else {
            debugPrint(
              '[PrayerNotificationService] Daily reminder ${item.id} error: $e',
            );
          }
        }
      }
    } catch (e) {
      debugPrint(
        '[PrayerNotificationService] _scheduleDailyIbadahReminders error: $e',
      );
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
        icon: '@drawable/ic_notification',
        color: Color(0xFFB2C8BA),
      );

      const NotificationDetails details =
          NotificationDetails(android: androidDetails);

      await _notificationsPlugin.show(
        id: 9999,
        title: 'Pengingat Sholat Aktif',
        body: 'Notifikasi pengingat waktu sholat Saka berhasil diaktifkan.',
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('[PrayerNotificationService] showTestNotification error: $e');
    }
  }

  /// Meminta izin Exact Alarm pada Android 12+
  Future<bool> requestExactAlarmPermission() async {
    try {
      if (Platform.isAndroid) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final res = await androidImpl?.requestExactAlarmsPermission();
        return res ?? true;
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] requestExactAlarmPermission error: $e');
    }
    return true;
  }

  /// Mengecek apakah izin Exact Alarm sudah aktif
  Future<bool> canScheduleExactAlarms() async {
    try {
      if (Platform.isAndroid) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final res = await androidImpl?.canScheduleExactNotifications();
        return res ?? true;
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] canScheduleExactAlarms error: $e');
    }
    return true;
  }

  /// Mengecek apakah aplikasi bebas dari pembatasan baterai (Android)
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      if (Platform.isAndroid) {
        final res = await _alarmPermChannel
            .invokeMethod<bool>('isIgnoringBatteryOptimizations');
        return res ?? true;
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] battery check error: $e');
    }
    return true;
  }

  /// Membuka pengaturan sistem untuk izin Exact Alarm
  Future<void> openExactAlarmSettings() async {
    try {
      if (Platform.isAndroid) {
        await _alarmPermChannel.invokeMethod('openExactAlarmSettings');
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] openExactAlarmSettings error: $e');
    }
  }

  /// Membuka pengaturan sistem untuk optimasi baterai
  Future<void> openBatteryOptimizationSettings() async {
    try {
      if (Platform.isAndroid) {
        await _alarmPermChannel.invokeMethod('openBatteryOptimizationSettings');
      }
    } catch (e) {
      debugPrint('[PrayerNotificationService] openBatteryOptimizationSettings error: $e');
    }
  }

  /// Mengembalikan jumlah jadwal pengingat sholat yang terdaftar aktif di sistem
  Future<int> getPendingNotificationCount() async {
    try {
      final pending = await _notificationsPlugin.pendingNotificationRequests();
      return pending.where((req) => req.id != testNotificationId).length;
    } catch (e) {
      debugPrint('[PrayerNotificationService] pendingNotificationRequests error: $e');
      return 0;
    }
  }

  /// Menjadwalkan 1 notifikasi uji coba adzan 5 detik dari sekarang dengan
  /// channel, suara, dan AndroidScheduleMode.exactAllowWhileIdle yang sama
  /// dengan jadwal asli (dengan fallback aman jika izin exact alarm belum diberikan).
  Future<bool> scheduleTestAdzanNotification({
    Duration delay = const Duration(seconds: 5),
  }) async {
    try {
      if (!_isInitialized) {
        await init();
      }
      await requestNotificationPermission();
      await requestExactAlarmPermission();
      _updateLocalTimeZone();

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        icon: '@drawable/ic_notification',
        color: Color(0xFFB2C8BA),
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
      );

      const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      final scheduled = tz.TZDateTime.now(tz.local).add(delay);

      try {
        await _notificationsPlugin.zonedSchedule(
          id: testNotificationId,
          title: 'Tes Notifikasi Adzan',
          body: 'Pengingat waktu sholat Saka berfungsi normal dan siap berbunyi tepat waktu.',
          scheduledDate: scheduled,
          notificationDetails: platformDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (e) {
        // Fallback jika izin Exact Alarm belum disetujui di Android 12+
        debugPrint('[PrayerNotificationService] exactAllowWhileIdle failed, falling back: $e');
        await _notificationsPlugin.zonedSchedule(
          id: testNotificationId,
          title: 'Tes Notifikasi Adzan',
          body: 'Pengingat waktu sholat Saka berfungsi normal dan siap berbunyi tepat waktu.',
          scheduledDate: scheduled,
          notificationDetails: platformDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[PrayerNotificationService] scheduleTestAdzanNotification error: $e');
      return false;
    }
  }
}

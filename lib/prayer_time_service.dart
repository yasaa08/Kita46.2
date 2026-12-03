import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CityPrayerData {
  final String name;
  final String province;
  final double lat;
  final double lng;
  final int gmtOffset;
  final bool isAutoDetected;

  const CityPrayerData({
    required this.name,
    required this.province,
    required this.lat,
    required this.lng,
    this.gmtOffset = 7,
    this.isAutoDetected = false,
  });
}

class MosqueThemeData {
  final String mosqueName;
  final String timePhaseName;
  final String assetPath;

  const MosqueThemeData({
    required this.mosqueName,
    required this.timePhaseName,
    required this.assetPath,
  });
}

class PrayerTimeService extends ChangeNotifier {
  static final PrayerTimeService _instance = PrayerTimeService._internal();
  factory PrayerTimeService() => _instance;
  PrayerTimeService._internal();

  static const List<CityPrayerData> supportedCities = [
    CityPrayerData(name: 'Jakarta', province: 'DKI Jakarta', lat: -6.2088, lng: 106.8456, gmtOffset: 7),
    CityPrayerData(name: 'Bandung', province: 'Jawa Barat', lat: -6.9175, lng: 107.6191, gmtOffset: 7),
    CityPrayerData(name: 'Surabaya', province: 'Jawa Timur', lat: -7.2575, lng: 112.7521, gmtOffset: 7),
    CityPrayerData(name: 'Yogyakarta', province: 'DI Yogyakarta', lat: -7.7956, lng: 110.3695, gmtOffset: 7),
    CityPrayerData(name: 'Semarang', province: 'Jawa Tengah', lat: -6.9667, lng: 110.4167, gmtOffset: 7),
    CityPrayerData(name: 'Solo (Surakarta)', province: 'Jawa Tengah', lat: -7.5755, lng: 110.8243, gmtOffset: 7),
    CityPrayerData(name: 'Medan', province: 'Sumatera Utara', lat: 3.5952, lng: 98.6722, gmtOffset: 7),
    CityPrayerData(name: 'Palembang', province: 'Sumatera Selatan', lat: -2.9761, lng: 104.7754, gmtOffset: 7),
    CityPrayerData(name: 'Padang', province: 'Sumatera Barat', lat: -0.9471, lng: 100.4172, gmtOffset: 7),
    CityPrayerData(name: 'Banda Aceh', province: 'Aceh', lat: 5.5483, lng: 95.3238, gmtOffset: 7),
    CityPrayerData(name: 'Pekanbaru', province: 'Riau', lat: 0.5071, lng: 101.4478, gmtOffset: 7),
    CityPrayerData(name: 'Bandar Lampung', province: 'Lampung', lat: -5.4500, lng: 105.2667, gmtOffset: 7),
    CityPrayerData(name: 'Banjarmasin', province: 'Kalimantan Selatan', lat: -3.3194, lng: 114.5908, gmtOffset: 8),
    CityPrayerData(name: 'Pontianak', province: 'Kalimantan Barat', lat: -0.0263, lng: 109.3425, gmtOffset: 7),
    CityPrayerData(name: 'Balikpapan', province: 'Kalimantan Timur', lat: -1.2379, lng: 116.8529, gmtOffset: 8),
    CityPrayerData(name: 'Samarinda', province: 'Kalimantan Timur', lat: -0.5021, lng: 117.1537, gmtOffset: 8),
    CityPrayerData(name: 'Makassar', province: 'Sulawesi Selatan', lat: -5.1477, lng: 119.4327, gmtOffset: 8),
    CityPrayerData(name: 'Manado', province: 'Sulawesi Utara', lat: 1.4748, lng: 124.8428, gmtOffset: 8),
    CityPrayerData(name: 'Denpasar', province: 'Bali', lat: -8.6705, lng: 115.2126, gmtOffset: 8),
    CityPrayerData(name: 'Mataram', province: 'Nusa Tenggara Barat', lat: -8.5833, lng: 116.1167, gmtOffset: 8),
    CityPrayerData(name: 'Kupang', province: 'Nusa Tenggara Timur', lat: -10.1772, lng: 123.6070, gmtOffset: 8),
    CityPrayerData(name: 'Ambon', province: 'Maluku', lat: -3.6554, lng: 128.1908, gmtOffset: 9),
    CityPrayerData(name: 'Jayapura', province: 'Papua', lat: -2.5337, lng: 140.7181, gmtOffset: 9),
  ];

  static const MethodChannel _locChannel = MethodChannel('com.kita462.quran/device_location');

  CityPrayerData _selectedCity = supportedCities[0];
  CityPrayerData get selectedCity => _selectedCity;

  bool _isAutoLocation = false;
  bool get isAutoLocation => _isAutoLocation;
  bool _isDetectingLocation = false;
  bool get isDetectingLocation => _isDetectingLocation;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isAutoLocation = prefs.getBool('is_auto_prayer_location') ?? false;

      if (_isAutoLocation) {
        final autoName = prefs.getString('auto_prayer_city_name');
        final autoProv = prefs.getString('auto_prayer_province') ?? 'Indonesia';
        final autoLat = prefs.getDouble('auto_prayer_lat');
        final autoLng = prefs.getDouble('auto_prayer_lng');
        final autoGmt = prefs.getInt('auto_prayer_gmt') ?? 7;

        if (autoName != null && autoLat != null && autoLng != null) {
          _selectedCity = CityPrayerData(
            name: autoName,
            province: autoProv,
            lat: autoLat,
            lng: autoLng,
            gmtOffset: autoGmt,
            isAutoDetected: true,
          );
        } else {
          await detectDeviceLocation(silent: true);
        }
      } else {
        final cityName = prefs.getString('selected_prayer_city');
        if (cityName != null) {
          final found = supportedCities.firstWhere(
            (c) => c.name.toLowerCase() == cityName.toLowerCase(),
            orElse: () => supportedCities[0],
          );
          _selectedCity = found;
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setCity(CityPrayerData city) async {
    _selectedCity = city;
    _isAutoLocation = city.isAutoDetected;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_auto_prayer_location', _isAutoLocation);
      if (!_isAutoLocation) {
        await prefs.setString('selected_prayer_city', city.name);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<bool> detectDeviceLocation({bool silent = false}) async {
    _isDetectingLocation = true;
    if (!silent) notifyListeners();

    try {
      // 1. Try Native Android LocationManager & Geocoder via MethodChannel
      try {
        final res = await _locChannel.invokeMethod('getDeviceLocation');
        if (res is Map) {
          final lat = (res['latitude'] as num?)?.toDouble();
          final lng = (res['longitude'] as num?)?.toDouble();
          String rawCity = (res['cityName'] as String?)?.trim() ?? '';
          String prov = (res['provinceName'] as String?)?.trim() ?? 'Indonesia';

          if (lat != null && lng != null) {
            String cleanName = rawCity.replaceAll(RegExp(r'^(Kabupaten|Kota|Kab\.)\s*', caseSensitive: false), '').trim();
            if (cleanName.isEmpty) {
              cleanName = _findClosestSupportedCity(lat, lng).name;
            }
            final gmt = _calculateGmtOffset(lng);

            final detected = CityPrayerData(
              name: cleanName,
              province: prov.isNotEmpty ? prov : 'Indonesia',
              lat: lat,
              lng: lng,
              gmtOffset: gmt,
              isAutoDetected: true,
            );

            _selectedCity = detected;
            _isAutoLocation = true;

            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('is_auto_prayer_location', true);
            await prefs.setString('auto_prayer_city_name', cleanName);
            await prefs.setString('auto_prayer_province', prov);
            await prefs.setDouble('auto_prayer_lat', lat);
            await prefs.setDouble('auto_prayer_lng', lng);
            await prefs.setInt('auto_prayer_gmt', gmt);

            _isDetectingLocation = false;
            notifyListeners();
            return true;
          }
        }
      } catch (e) {
        debugPrint('Native location check skipped/failed: $e');
      }

      // 2. Fallback to HTTPS IP Geolocation (reliable on mobile & emulator)
      try {
        final uri = Uri.parse('https://ipwho.is/');
        final response = await http.get(uri).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            final lat = (data['latitude'] as num?)?.toDouble();
            final lng = (data['longitude'] as num?)?.toDouble();
            String rawCity = (data['city'] as String?)?.trim() ?? '';
            String prov = (data['region'] as String?)?.trim() ?? 'Indonesia';
            String timezone = (data['timezone']?['id'] as String?) ?? '';

            if (lat != null && lng != null) {
              String cleanName = rawCity.replaceAll(RegExp(r'^(Kabupaten|Kota|Kab\.)\s*', caseSensitive: false), '').trim();
              if (cleanName.isEmpty) {
                cleanName = _findClosestSupportedCity(lat, lng).name;
              }
              final gmt = _calculateGmtOffset(lng, timezone);

              final detected = CityPrayerData(
                name: cleanName,
                province: prov,
                lat: lat,
                lng: lng,
                gmtOffset: gmt,
                isAutoDetected: true,
              );

              _selectedCity = detected;
              _isAutoLocation = true;

              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('is_auto_prayer_location', true);
              await prefs.setString('auto_prayer_city_name', cleanName);
              await prefs.setString('auto_prayer_province', prov);
              await prefs.setDouble('auto_prayer_lat', lat);
              await prefs.setDouble('auto_prayer_lng', lng);
              await prefs.setInt('auto_prayer_gmt', gmt);

              _isDetectingLocation = false;
              notifyListeners();
              return true;
            }
          }
        }
      } catch (e) {
        debugPrint('HTTPS IP location fallback failed: $e');
      }

      // 3. Fallback to HTTP IP Geolocation
      try {
        final uri = Uri.parse('http://ip-api.com/json/?fields=status,city,regionName,lat,lon,timezone');
        final response = await http.get(uri).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success') {
            final lat = (data['lat'] as num).toDouble();
            final lng = (data['lon'] as num).toDouble();
            String rawCity = (data['city'] as String?)?.trim() ?? '';
            String prov = (data['regionName'] as String?)?.trim() ?? 'Indonesia';
            String timezone = (data['timezone'] as String?) ?? '';

            String cleanName = rawCity.replaceAll(RegExp(r'^(Kabupaten|Kota|Kab\.)\s*', caseSensitive: false), '').trim();
            if (cleanName.isEmpty) {
              cleanName = _findClosestSupportedCity(lat, lng).name;
            }
            final gmt = _calculateGmtOffset(lng, timezone);

            final detected = CityPrayerData(
              name: cleanName,
              province: prov,
              lat: lat,
              lng: lng,
              gmtOffset: gmt,
              isAutoDetected: true,
            );

            _selectedCity = detected;
            _isAutoLocation = true;

            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('is_auto_prayer_location', true);
            await prefs.setString('auto_prayer_city_name', cleanName);
            await prefs.setString('auto_prayer_province', prov);
            await prefs.setDouble('auto_prayer_lat', lat);
            await prefs.setDouble('auto_prayer_lng', lng);
            await prefs.setInt('auto_prayer_gmt', gmt);

            _isDetectingLocation = false;
            notifyListeners();
            return true;
          }
        }
      } catch (e) {
        debugPrint('IP location fallback failed: $e');
      }
    } catch (_) {}

    _isDetectingLocation = false;
    notifyListeners();
    return false;
  }

  CityPrayerData _findClosestSupportedCity(double lat, double lng) {
    CityPrayerData closest = supportedCities[0];
    double minDist = double.infinity;
    for (final c in supportedCities) {
      final d = pow(c.lat - lat, 2) + pow(c.lng - lng, 2);
      if (d < minDist) {
        minDist = d.toDouble();
        closest = c;
      }
    }
    return closest;
  }

  int _calculateGmtOffset(double lng, [String? timezone]) {
    if (timezone != null) {
      if (timezone.contains('Jayapura')) return 9;
      if (timezone.contains('Makassar')) return 8;
      if (timezone.contains('Jakarta')) return 7;
    }
    if (lng >= 125.0) return 9;
    if (lng >= 114.5) return 8;
    return 7;
  }

  /// Accurate calculation of Islamic prayer times for Indonesian region (Kemenag standard parameters)
  Map<String, String> getPrayerTimes([DateTime? date]) {
    final d = date ?? DateTime.now();
    final lat = _selectedCity.lat;
    final lng = _selectedCity.lng;
    final timezone = _selectedCity.gmtOffset;

    final julianDay = _calcJulianDay(d.year, d.month, d.day);
    final dVal = julianDay - 2451545.0;

    // Sun coordinates
    final q = 280.459 + 0.98564736 * dVal;
    final g = (357.529 + 0.98560028 * dVal) * pi / 180.0;
    final l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) % 360;
    final e = 23.439 - 0.00000036 * dVal;

    final sinDec = sin(e * pi / 180.0) * sin(l * pi / 180.0);
    final dec = asin(sinDec); // Declination in radians

    // Equation of time in hours
    final ra = atan2(cos(e * pi / 180.0) * sin(l * pi / 180.0), cos(l * pi / 180.0)) * 180.0 / pi;
    final eqt = (q / 15.0) - (ra / 15.0);

    // Noon / Dzuhur time in hours
    final noon = 12.0 + timezone - (lng / 15.0) - eqt;

    // Subuh: Sun angle 20 degrees below horizon (Kemenag standard)
    final subuhAngle = 20.0 * pi / 180.0;
    final cosSubuhH = (-sin(subuhAngle) - sin(lat * pi / 180.0) * sinDec) / (cos(lat * pi / 180.0) * cos(dec));
    final subuhH = (cosSubuhH >= -1.0 && cosSubuhH <= 1.0) ? acos(cosSubuhH) * 180.0 / pi : 108.0;
    final subuhTime = noon - (subuhH / 15.0);

    // Terbit / Sunrise: Sun angle 0.833 degrees
    final sunriseAngle = 0.833 * pi / 180.0;
    final cosSunriseH = (-sin(sunriseAngle) - sin(lat * pi / 180.0) * sinDec) / (cos(lat * pi / 180.0) * cos(dec));
    final sunriseH = (cosSunriseH >= -1.0 && cosSunriseH <= 1.0) ? acos(cosSunriseH) * 180.0 / pi : 90.0;
    final sunriseTime = noon - (sunriseH / 15.0);

    // Ashar: Shadow factor = 1 (Shafi'i standard)
    final asharFactor = 1.0;
    final asharAngle = atan(1.0 / (asharFactor + tan((lat * pi / 180.0 - dec).abs())));
    final cosAsharH = (sin(asharAngle) - sin(lat * pi / 180.0) * sinDec) / (cos(lat * pi / 180.0) * cos(dec));
    final asharH = (cosAsharH >= -1.0 && cosAsharH <= 1.0) ? acos(cosAsharH) * 180.0 / pi : 60.0;
    final asharTime = noon + (asharH / 15.0);

    // Maghrib: Sun angle 0.833 degrees
    final maghribTime = noon + (sunriseH / 15.0) + (2.0 / 60.0); // +2 min ihtiyat

    // Isya: Sun angle 18 degrees below horizon (Kemenag standard)
    final isyaAngle = 18.0 * pi / 180.0;
    final cosIsyaH = (-sin(isyaAngle) - sin(lat * pi / 180.0) * sinDec) / (cos(lat * pi / 180.0) * cos(dec));
    final isyaH = (cosIsyaH >= -1.0 && cosIsyaH <= 1.0) ? acos(cosIsyaH) * 180.0 / pi : 108.0;
    final isyaTime = noon + (isyaH / 15.0) + (2.0 / 60.0);

    return {
      'Subuh': _formatHour(subuhTime + (2.0 / 60.0)),
      'Terbit': _formatHour(sunriseTime),
      'Dzuhur': _formatHour(noon + (2.0 / 60.0)),
      'Ashar': _formatHour(asharTime + (2.0 / 60.0)),
      'Maghrib': _formatHour(maghribTime),
      'Isya': _formatHour(isyaTime),
    };
  }

  double _calcJulianDay(int year, int month, int day) {
    if (month <= 2) {
      year -= 1;
      month += 12;
    }
    final a = (year / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (year + 4716)).floor() + (30.6001 * (month + 1)).floor() + day + b - 1524.5;
  }

  String _formatHour(double hours) {
    var h = hours.floor();
    var m = ((hours - h) * 60).round();
    if (m >= 60) {
      h += 1;
      m -= 60;
    }
    h = h % 24;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// Returns the next upcoming prayer for right now.
  Map<String, String> getNextPrayer() {
    final now = DateTime.now();
    final prayers = getPrayerTimes(now);
    final nowMinutes = now.hour * 60 + now.minute;

    int toMinutes(String timeStr) {
      final parts = timeStr.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    final subuhMin = toMinutes(prayers['Subuh']!);
    final dzuhurMin = toMinutes(prayers['Dzuhur']!);
    final asharMin = toMinutes(prayers['Ashar']!);
    final maghribMin = toMinutes(prayers['Maghrib']!);
    final isyaMin = toMinutes(prayers['Isya']!);

    if (nowMinutes < subuhMin) {
      return {'name': 'Subuh', 'time': prayers['Subuh']!};
    } else if (nowMinutes < dzuhurMin) {
      return {'name': 'Dzuhur', 'time': prayers['Dzuhur']!};
    } else if (nowMinutes < asharMin) {
      return {'name': 'Ashar', 'time': prayers['Ashar']!};
    } else if (nowMinutes < maghribMin) {
      return {'name': 'Maghrib', 'time': prayers['Maghrib']!};
    } else if (nowMinutes < isyaMin) {
      return {'name': 'Isya', 'time': prayers['Isya']!};
    } else {
      // Next day Subuh
      return {'name': 'Subuh', 'time': prayers['Subuh']!};
    }
  }

  /// Returns the Duration remaining until the next prayer time.
  Duration getCountdownToNextPrayer() {
    final now = DateTime.now();
    final prayers = getPrayerTimes(now);
    final next = getNextPrayer();
    final nextTimeStr = next['time']!;
    final parts = nextTimeStr.split(':');
    final nextHour = int.parse(parts[0]);
    final nextMinute = int.parse(parts[1]);

    var nextDateTime = DateTime(now.year, now.month, now.day, nextHour, nextMinute);
    // If next prayer is tomorrow's Subuh
    if (nextDateTime.isBefore(now) || nextDateTime.isAtSameMomentAs(now)) {
      nextDateTime = nextDateTime.add(const Duration(days: 1));
    }
    return nextDateTime.difference(now);
  }

  /// Returns a formatted countdown string like "05:15:57"
  String getFormattedCountdown() {
    final duration = getCountdownToNextPrayer();
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Returns progress (0.0 to 1.0) of time elapsed between current and next prayer.
  /// 0.0 = just passed current prayer, 1.0 = about to reach next prayer.
  double getProgressToNextPrayer() {
    final now = DateTime.now();
    final prayers = getPrayerTimes(now);
    final nowMinutes = now.hour * 60 + now.minute + now.second / 60.0;

    int toMinutes(String timeStr) {
      final parts = timeStr.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    final prayerOrder = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];
    final prayerMinutes = prayerOrder.map((p) => toMinutes(prayers[p]!)).toList();

    // Find which interval we're in
    for (int i = 0; i < prayerMinutes.length; i++) {
      if (nowMinutes < prayerMinutes[i]) {
        final prevMinutes = i == 0
            ? prayerMinutes.last - 1440 // previous day's Isya
            : prayerMinutes[i - 1].toDouble();
        final nextMinutes = prayerMinutes[i].toDouble();
        final totalInterval = nextMinutes - prevMinutes;
        if (totalInterval <= 0) return 0.5;
        final elapsed = nowMinutes - prevMinutes;
        return (elapsed / totalInterval).clamp(0.0, 1.0);
      }
    }
    // After Isya - counting to tomorrow's Subuh
    final prevMinutes = prayerMinutes.last.toDouble();
    final nextMinutes = prayerMinutes.first.toDouble() + 1440;
    final totalInterval = nextMinutes - prevMinutes;
    if (totalInterval <= 0) return 0.5;
    final elapsed = nowMinutes - prevMinutes;
    return (elapsed / totalInterval).clamp(0.0, 1.0);
  }

  /// Calculates Islamic / Hijri date string
  String getHijriDateString([DateTime? date]) {
    final d = date ?? DateTime.now();
    final dayNames = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jum\'at', 'Sabtu', 'Ahad'];
    final dayName = dayNames[d.weekday - 1];

    // Hijri calculation approximation (Kuwaiti algorithm)
    final jd = _calcJulianDay(d.year, d.month, d.day).round();
    final l = jd - 1948440 + 10632;
    final n = ((l - 1) / 10631).floor();
    final l2 = l - 10631 * n + 354;
    final j = ((10985 - l2) / 5316).floor() * ((50 * l2) / 17719).floor() + ((l2 / 5670).floor()) * ((43 * l2) / 15238).floor();
    final l3 = l2 - ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() - (j / 16).floor() * ((15238 * j) / 43).floor() + 29;
    final hijriMonthIndex = ((24 * l3) / 709).floor();
    final hijriDay = (l3 - ((709 * hijriMonthIndex) / 24).floor()).toInt();
    final hijriYear = (30 * n + j - 30).toInt();

    final hijriMonths = [
      'Muharram', 'Safar', 'Rabiul Awwal', 'Rabiul Akhir',
      'Jumadil Awwal', 'Jumadil Akhir', 'Rajab', 'Sya\'ban',
      'Ramadhan', 'Syawwal', 'Dzulqa\'dah', 'Dzulhijjah'
    ];

    final monthName = (hijriMonthIndex >= 1 && hijriMonthIndex <= 12)
        ? hijriMonths[hijriMonthIndex - 1]
        : 'Hijriyah';

    return '$dayName, $hijriDay $monthName $hijriYear H';
  }

  /// Dynamic rotating mosque photo based on Day of Year and Time of Day (Subuh, Siang, Senja, Malam)
  MosqueThemeData getCurrentMosqueTheme() {
    final now = DateTime.now();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    final mosqueIndex = dayOfYear % 3; // 3 Mosques rotation

    final hour = now.hour;
    String phase;
    if (hour >= 4 && hour < 6) {
      phase = 'Subuh';
    } else if (hour >= 6 && hour < 15) {
      phase = 'Siang';
    } else if (hour >= 15 && hour < 18) {
      phase = 'Senja';
    } else {
      phase = 'Malam';
    }

    if (mosqueIndex == 0) {
      // 1. Masjid 1
      switch (phase) {
        case 'Subuh':
          return const MosqueThemeData(
            mosqueName: 'Masjid 1',
            timePhaseName: 'Fajar Subuh',
            assetPath: 'assets/images/masjid/masjid1_subuh.jpg',
          );
        case 'Siang':
          return const MosqueThemeData(
            mosqueName: 'Masjid 1',
            timePhaseName: 'Siang Hari',
            assetPath: 'assets/images/masjid/masjid1_siang.jpg',
          );
        case 'Senja':
          return const MosqueThemeData(
            mosqueName: 'Masjid 1',
            timePhaseName: 'Senja Sore',
            assetPath: 'assets/images/masjid/masjid1_sore.jpg',
          );
        case 'Malam':
        default:
          return const MosqueThemeData(
            mosqueName: 'Masjid 1',
            timePhaseName: 'Malam Hari',
            assetPath: 'assets/images/masjid/masjid1_malam.jpg',
          );
      }
    } else if (mosqueIndex == 1) {
      // 2. Masjid 2
      switch (phase) {
        case 'Subuh':
          return const MosqueThemeData(
            mosqueName: 'Masjid 2',
            timePhaseName: 'Fajar Subuh',
            assetPath: 'assets/images/masjid/masjid2_subuh.jpg',
          );
        case 'Siang':
          return const MosqueThemeData(
            mosqueName: 'Masjid 2',
            timePhaseName: 'Siang Hari',
            assetPath: 'assets/images/masjid/masjid2_siang.jpg',
          );
        case 'Senja':
          return const MosqueThemeData(
            mosqueName: 'Masjid 2',
            timePhaseName: 'Senja Sore',
            assetPath: 'assets/images/masjid/masjid2_sore.jpg',
          );
        case 'Malam':
        default:
          return const MosqueThemeData(
            mosqueName: 'Masjid 2',
            timePhaseName: 'Malam Hari',
            assetPath: 'assets/images/masjid/masjid2_malam.jpg',
          );
      }
    } else {
      // 3. Masjid 3
      switch (phase) {
        case 'Subuh':
          return const MosqueThemeData(
            mosqueName: 'Masjid 3',
            timePhaseName: 'Fajar Subuh',
            assetPath: 'assets/images/masjid/masjid3_subuh.jpg',
          );
        case 'Siang':
          return const MosqueThemeData(
            mosqueName: 'Masjid 3',
            timePhaseName: 'Siang Hari',
            assetPath: 'assets/images/masjid/masjid3_siang.jpg',
          );
        case 'Senja':
          return const MosqueThemeData(
            mosqueName: 'Masjid 3',
            timePhaseName: 'Senja Sore',
            assetPath: 'assets/images/masjid/masjid3_sore.jpg',
          );
        case 'Malam':
        default:
          return const MosqueThemeData(
            mosqueName: 'Masjid 3',
            timePhaseName: 'Malam Hari',
            assetPath: 'assets/images/masjid/masjid3_malam.jpg',
          );
      }
    }
  }
}

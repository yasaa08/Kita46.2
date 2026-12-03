import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/auth_guard.dart';
import '../widget_service.dart';

class Pr13Summary {
  final String displayText;
  final int? activePrId;
  final String? activePrTitle;
  final int activeCount;
  final bool hasAnyActivity;
  final bool allCompleted;

  const Pr13Summary({
    required this.displayText,
    required this.activePrId,
    required this.activePrTitle,
    required this.activeCount,
    required this.hasAnyActivity,
    required this.allCompleted,
  });
}

/// Sumber kebenaran tunggal untuk progres Dzikir PR 13:
/// - Auto-reset berbasis waktu WIB (UTC+7):
///   * PR 1–13 (kecuali PR 9): melewati pukul 03:00 WIB -> reset `count = 0`
///     untuk setiap PR yang sudah mencapai/melebihi target (`count >= target`).
///   * Khusus PR 9: reset otomatis 2x sehari setiap melewati 03:00 WIB (`pagi`)
///     dan 15:00 WIB (`sore`) dengan penanda slot `YYYY-MM-DD_pagi` / `YYYY-MM-DD_sore`.
/// - Ringkasan berurutan dari PR 1 -> PR 13 untuk kartu Beranda & Android Home Widget.
class Pr13ProgressService {
  Pr13ProgressService._();

  static const String _prefLastDailyResetCycle = 'pr13_last_daily_reset_cycle';
  static const String _prefLastPr9ResetSlot = 'pr13_last_pr9_reset_slot';
  static const String _prefCountPrefix = 'pr13_v2_count_';

  /// Cache in-memory untuk Mode Tamu (tidak disimpan permanen).
  static final Map<int, int> _guestCounts = {};

  static final ValueNotifier<Pr13Summary> summaryNotifier =
      ValueNotifier<Pr13Summary>(
    const Pr13Summary(
      displayText: 'Mulai dzikir',
      activePrId: null,
      activePrTitle: null,
      activeCount: 0,
      hasAnyActivity: false,
      allCompleted: false,
    ),
  );

  /// Waktu saat ini dalam WIB (UTC+7).
  static DateTime nowWib() =>
      DateTime.now().toUtc().add(const Duration(hours: 7));

  static String _formatDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Kunci siklus harian berbasis batas pukul 03:00 WIB.
  /// Sebelum pukul 03:00 WIB masih dihitung sebagai siklus hari sebelumnya.
  static String dailyCycleKey([DateTime? wibNow]) {
    final wib = wibNow ?? nowWib();
    final shifted = wib.subtract(const Duration(hours: 3));
    return _formatDate(shifted);
  }

  /// Kunci slot khusus PR 9:
  /// - 03:00..14:59 WIB -> `YYYY-MM-DD_pagi`
  /// - 15:00..23:59 WIB -> `YYYY-MM-DD_sore`
  /// - 00:00..02:59 WIB -> `(YYYY-MM-DD - 1 hari)_sore`
  static String pr9SlotKey([DateTime? wibNow]) {
    final wib = wibNow ?? nowWib();
    if (wib.hour >= 3 && wib.hour < 15) {
      return '${_formatDate(wib)}_pagi';
    }
    if (wib.hour >= 15) {
      return '${_formatDate(wib)}_sore';
    }
    final yesterday = wib.subtract(const Duration(days: 1));
    return '${_formatDate(yesterday)}_sore';
  }

  /// Tipe sesi PR 9 saat ini ('pagi' untuk 03:00–14:59 WIB, 'sore' untuk 15:00–02:59 WIB).
  static String pr9SessionType([DateTime? wibNow]) {
    final wib = wibNow ?? nowWib();
    return (wib.hour >= 3 && wib.hour < 15) ? 'pagi' : 'sore';
  }

  static int targetForId(int id) {
    if (id == 9) return 3;
    if (id == 12) return 400;
    return 100;
  }

  static String titleForId(int id) => 'PR-$id';

  static int? parseIdFromTitle(String title) {
    final m = RegExp(r'PR[-\s]*(\d+)', caseSensitive: false).firstMatch(title);
    if (m == null) return null;
    return int.tryParse(m.group(1)!);
  }

  static String _countKey(int id) => '$_prefCountPrefix${titleForId(id)}';

  /// Hitung teks ringkasan berurutan dari PR 1 hingga PR 13:
  /// 1. Semua `0` -> `"Mulai dzikir"`
  /// 2. Ada minimal 1 PR `> 0` -> ambil PR pertama (1..13) yang `count < target`,
  ///    tampilkan `"PR <nomor> Count <count>"` (mis. PR 1 masih 0 tapi PR 6 = 30 -> `"PR 1 Count 0"`).
  /// 3. Semua PR 1..13 mencapai target -> `"PR 13 Selesai"`.
  static Pr13Summary computeSummary(Map<int, int> counts) {
    bool hasAny = false;
    for (int id = 1; id <= 13; id++) {
      if ((counts[id] ?? 0) > 0) {
        hasAny = true;
        break;
      }
    }

    if (!hasAny) {
      return const Pr13Summary(
        displayText: 'Mulai dzikir',
        activePrId: null,
        activePrTitle: null,
        activeCount: 0,
        hasAnyActivity: false,
        allCompleted: false,
      );
    }

    for (int id = 1; id <= 13; id++) {
      final c = counts[id] ?? 0;
      final t = targetForId(id);
      if (c < t) {
        return Pr13Summary(
          displayText: 'PR $id Count $c',
          activePrId: id,
          activePrTitle: titleForId(id),
          activeCount: c,
          hasAnyActivity: true,
          allCompleted: false,
        );
      }
    }

    return Pr13Summary(
      displayText: 'PR 13 Selesai',
      activePrId: 13,
      activePrTitle: titleForId(13),
      activeCount: counts[13] ?? targetForId(13),
      hasAnyActivity: true,
      allCompleted: true,
    );
  }

  /// Baca seluruh hitungan PR 1..13 dari penyimpanan lokal (atau memori untuk Tamu).
  static Future<Map<int, int>> getAllCounts() async {
    if (!AuthGuard.isLoggedIn) {
      return {for (int id = 1; id <= 13; id++) id: _guestCounts[id] ?? 0};
    }

    final prefs = await SharedPreferences.getInstance();
    final todayLegacy = _formatDate(DateTime.now());
    final Map<int, int> result = {};
    for (int id = 1; id <= 13; id++) {
      final key = _countKey(id);
      int? stored = prefs.getInt(key);
      if (stored == null) {
        // Migrasi sekali dari key lama `pr13_count_YYYY-MM-DD_PR-X`
        final legacy =
            prefs.getInt('pr13_count_${todayLegacy}_${titleForId(id)}');
        if (legacy != null && legacy > 0) {
          stored = legacy;
          await prefs.setInt(key, stored);
        } else {
          stored = 0;
        }
      }
      result[id] = stored;
    }
    return result;
  }

  /// Cek & jalankan auto-reset berbasis waktu WIB (03:00 WIB & PR 9 03:00/15:00 WIB),
  /// sinkronkan Firestore bila login, dan perbarui Beranda + Android Widget.
  static Future<Map<int, int>> checkAndApplyAutoReset({
    bool syncRemote = true,
  }) async {
    final wib = nowWib();
    final currentCycle = dailyCycleKey(wib);
    final currentPr9Slot = pr9SlotKey(wib);

    if (!AuthGuard.isLoggedIn) {
      final counts = {for (int id = 1; id <= 13; id++) id: _guestCounts[id] ?? 0};
      await _publishSummary(counts, cycleKey: currentCycle, updateWidget: false);
      return counts;
    }

    final prefs = await SharedPreferences.getInstance();
    final counts = await getAllCounts();

    final lastDailyCycle = prefs.getString(_prefLastDailyResetCycle);
    final lastPr9Slot = prefs.getString(_prefLastPr9ResetSlot);

    final Set<int> resetIds = {};

    // 1. PR 1–13 (KECUALI PR 9): melewati 03:00 WIB -> reset PR yang sudah >= target
    if (lastDailyCycle == null) {
      await prefs.setString(_prefLastDailyResetCycle, currentCycle);
    } else if (lastDailyCycle != currentCycle) {
      for (int id = 1; id <= 13; id++) {
        if (id == 9) continue;
        final c = counts[id] ?? 0;
        if (c >= targetForId(id)) {
          counts[id] = 0;
          await prefs.setInt(_countKey(id), 0);
          resetIds.add(id);
        }
      }
      await prefs.setString(_prefLastDailyResetCycle, currentCycle);
    }

    // 2. Khusus PR 9: melewati 03:00 WIB (pagi) atau 15:00 WIB (sore) -> reset
    if (lastPr9Slot == null) {
      await prefs.setString(_prefLastPr9ResetSlot, currentPr9Slot);
    } else if (lastPr9Slot != currentPr9Slot) {
      if ((counts[9] ?? 0) != 0) {
        counts[9] = 0;
        await prefs.setInt(_countKey(9), 0);
        resetIds.add(9);
      }
      await prefs.setString(_prefLastPr9ResetSlot, currentPr9Slot);
    }

    // 3. Sinkronkan dari & ke Firestore jika login
    final user = FirebaseAuth.instance.currentUser;
    if (syncRemote && user != null && !user.isAnonymous) {
      try {
        final col = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('pr13_progress');

        // Dorong reset lokal ke Firestore terlebih dahulu
        if (resetIds.isNotEmpty) {
          final batch = FirebaseFirestore.instance.batch();
          for (final id in resetIds) {
            final docRef = col.doc(titleForId(id));
            final payload = <String, dynamic>{
              'count': 0,
              'completedToday': false,
              'lastResetDate': currentCycle,
              'lastUpdated': FieldValue.serverTimestamp(),
            };
            if (id == 9) {
              payload['sessionType'] = pr9SessionType(wib);
              payload['sessionDate'] = currentCycle;
              payload['pr9Slot'] = currentPr9Slot;
            }
            batch.set(docRef, payload, SetOptions(merge: true));
          }
          await batch.commit();
        }

        // Tarik data terbaru dari Firestore & terapkan aturan auto-reset yang sama
        final snapshot = await col.get();
        final WriteBatch remoteFixBatch = FirebaseFirestore.instance.batch();
        bool hasRemoteFixes = false;

        for (final doc in snapshot.docs) {
          final id = parseIdFromTitle(doc.id);
          if (id == null || id < 1 || id > 13) continue;
          if (resetIds.contains(id)) continue;

          final data = doc.data();
          final remoteCount = (data['count'] as int?) ?? 0;

          if (id == 9) {
            final remoteSlot = data['pr9Slot'] as String?;
            final legacySession = data['sessionType'] as String?;
            final legacyDate = data['sessionDate'] as String?;
            final isSameSlot = remoteSlot == currentPr9Slot ||
                (remoteSlot == null &&
                    legacyDate == currentCycle &&
                    legacySession == pr9SessionType(wib));

            if (!isSameSlot && remoteCount > 0) {
              // Slot PR 9 di Firestore sudah lewat -> reset
              remoteFixBatch.set(
                doc.reference,
                {
                  'count': 0,
                  'completedToday': false,
                  'sessionType': pr9SessionType(wib),
                  'sessionDate': currentCycle,
                  'pr9Slot': currentPr9Slot,
                  'lastUpdated': FieldValue.serverTimestamp(),
                },
                SetOptions(merge: true),
              );
              hasRemoteFixes = true;
            } else if (isSameSlot && remoteCount > (counts[9] ?? 0)) {
              counts[9] = remoteCount;
              await prefs.setInt(_countKey(9), remoteCount);
            }
          } else {
            final remoteCycle = data['lastResetDate'] as String?;
            final isStaleCycle =
                remoteCycle != null && remoteCycle != currentCycle;
            if (isStaleCycle && remoteCount >= targetForId(id)) {
              // PR sudah tuntas di siklus sebelumnya -> reset di Firestore
              remoteFixBatch.set(
                doc.reference,
                {
                  'count': 0,
                  'completedToday': false,
                  'lastResetDate': currentCycle,
                  'lastUpdated': FieldValue.serverTimestamp(),
                },
                SetOptions(merge: true),
              );
              hasRemoteFixes = true;
            } else if (remoteCount > (counts[id] ?? 0)) {
              counts[id] = remoteCount;
              await prefs.setInt(_countKey(id), remoteCount);
            }
          }
        }

        if (hasRemoteFixes) {
          await remoteFixBatch.commit();
        }
      } catch (e) {
        debugPrint('[Pr13ProgressService] syncRemote error: $e');
      }
    }

    await _publishSummary(counts, cycleKey: currentCycle, updateWidget: true);
    return counts;
  }

  /// Simpan perubahan hitungan untuk 1 PR (dipanggil saat tap tasbih atau reset),
  /// lalu hitung ulang ringkasan berurutan dan perbarui Beranda + Firestore + Widget.
  static Future<void> saveCount({
    required int id,
    required int count,
    bool syncFirestore = true,
  }) async {
    final safeCount = count < 0 ? 0 : count;
    final wib = nowWib();
    final currentCycle = dailyCycleKey(wib);
    final currentPr9Slot = pr9SlotKey(wib);

    if (!AuthGuard.isLoggedIn) {
      _guestCounts[id] = safeCount;
      final counts = {for (int i = 1; i <= 13; i++) i: _guestCounts[i] ?? 0};
      await _publishSummary(counts, cycleKey: currentCycle, updateWidget: false);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_countKey(id), safeCount);
    await prefs.setString(_prefLastDailyResetCycle, currentCycle);
    if (id == 9) {
      await prefs.setString(_prefLastPr9ResetSlot, currentPr9Slot);
    }

    final counts = await getAllCounts();
    counts[id] = safeCount;

    final summary = await _publishSummary(
      counts,
      cycleKey: currentCycle,
      updateWidget: true,
    );

    if (syncFirestore) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && !user.isAnonymous) {
        try {
          final target = targetForId(id);
          final data = <String, dynamic>{
            'count': safeCount,
            'completedToday': safeCount >= target,
            'lastResetDate': currentCycle,
            'lastUpdated': FieldValue.serverTimestamp(),
          };
          if (id == 9) {
            data['sessionType'] = pr9SessionType(wib);
            data['sessionDate'] = currentCycle;
            data['pr9Slot'] = currentPr9Slot;
          }

          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('pr13_progress')
              .doc(titleForId(id))
              .set(data, SetOptions(merge: true));

          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .set({
            'last_pr13_title': summary.activePrTitle ?? '',
            'last_pr13_count': summary.activeCount,
            'last_pr13_date': currentCycle,
            'last_pr13_display': summary.displayText,
          }, SetOptions(merge: true));
        } catch (e) {
          debugPrint('[Pr13ProgressService] saveCount Firestore error: $e');
        }
      }
    }
  }

  static Future<Pr13Summary> _publishSummary(
    Map<int, int> counts, {
    required String cycleKey,
    required bool updateWidget,
  }) async {
    final summary = computeSummary(counts);
    summaryNotifier.value = summary;

    WidgetService.lastPr13Notifier.value = {
      'title': summary.activePrTitle ?? '',
      'count': summary.activeCount,
      'date': cycleKey,
      'display': summary.displayText,
      'hasAnyActivity': summary.hasAnyActivity,
      'allCompleted': summary.allCompleted,
      'activePrId': summary.activePrId,
    };

    if (updateWidget) {
      await WidgetService.updateWidget(
        prTitle: summary.activePrTitle ?? '',
        prCount: summary.activeCount.toString(),
        prDate: cycleKey,
        prDisplay: summary.displayText,
        prHasActivity: summary.hasAnyActivity,
      );
    }

    return summary;
  }
}

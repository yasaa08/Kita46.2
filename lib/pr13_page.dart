import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'services/pr13_progress_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pr13_detail_page.dart';
import 'app_settings.dart';
import 'main.dart';
import 'theme/app_typography.dart';
import 'utils/auth_guard.dart';

class Pr13Page extends StatefulWidget {
  const Pr13Page({super.key});

  @override
  State<Pr13Page> createState() => _Pr13PageState();
}

class _Pr13PageState extends State<Pr13Page> {
  List _pr13List = [];
  bool _isLoading = true;
  final Map<String, int> _countsToday = {};

  final AppSettings _settings = AppSettings();

  bool get _isGuest => !AuthGuard.isLoggedIn;

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/PR 13/pr13.json');
      final data = json.decode(response);
      if (mounted) {
        setState(() {
          _pr13List = data;
          _isLoading = false;
        });
        _loadProgressToday();
      }
    } catch (e) {
      debugPrint("Error reading PR13 JSON: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        _loadProgressToday();
      }
    }
  }

  String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  int _targetFor(Map<String, dynamic> doa) {
    final id = (doa['id'] as int?) ?? 0;
    if (id == 9) return 3;
    if (id == 12) return 400;
    return 100;
  }

  Future<void> _loadProgressToday() async {
    final countsById = await Pr13ProgressService.checkAndApplyAutoReset();
    final Map<String, int> nextCounts = {};
    for (int id = 1; id <= 13; id++) {
      final c = countsById[id] ?? 0;
      if (c > 0) {
        nextCounts[Pr13ProgressService.titleForId(id)] = c;
      }
    }

    if (mounted) {
      setState(() {
        _countsToday
          ..clear()
          ..addAll(nextCounts);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    readJson();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  Future<void> _openDetail(Map<String, dynamic> doa, {int? index}) async {
    if (AppSettings().hapticEnabled) AppHaptics.light();

    final title = (doa['title'] ?? '').toString();
    int? savedCount = _isGuest ? null : _countsToday[title];

    final user = FirebaseAuth.instance.currentUser;
    if (!_isGuest && user != null && !user.isAnonymous) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('pr13_progress')
            .doc(title)
            .get();
        if (doc.exists) {
          final data = doc.data();
          final today = _todayStr();
          if (data?['lastResetDate'] == today ||
              data?['sessionDate'] == today) {
            final remoteCount = data?['count'] as int?;
            if (remoteCount != null &&
                (savedCount == null || remoteCount > savedCount)) {
              savedCount = remoteCount;
            }
          }
        }
      } catch (_) {}
    }

    final resolvedIndex =
        index ?? _pr13List.indexWhere((e) => e['title'] == doa['title']);

    if (mounted) {
      await Navigator.push(
        context,
        buildParallaxSlideRoute(Pr13DetailPage(
          doaData: doa,
          initialCount: savedCount,
          pr13List: _pr13List.cast<Map<String, dynamic>>(),
          currentIndex: resolvedIndex >= 0 ? resolvedIndex : 0,
        )),
      );
      if (mounted) {
        await _loadProgressToday();
      }
    }
  }

  void _continueNextUnfinished() {
    if (_pr13List.isEmpty) return;
    int targetIdx = _pr13List.indexWhere((item) {
      final doa = Map<String, dynamic>.from(item);
      final title = (doa['title'] ?? '').toString();
      final count = _countsToday[title] ?? 0;
      return count < _targetFor(doa);
    });
    if (targetIdx < 0) targetIdx = 0;
    _openDetail(
      Map<String, dynamic>.from(_pr13List[targetIdx]),
      index: targetIdx,
    );
  }

  Widget _buildProgressCard(
    ColorScheme colorScheme,
    int completedCount,
    int totalCount,
    double progress,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: colorScheme.primary,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PROGRES HARI INI',
                        style: AppTypography.label(
                          size: 11,
                          weight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: colorScheme.onPrimary.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$completedCount / $totalCount Selesai',
                        style: AppTypography.headline(
                          size: 20,
                          weight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: colorScheme.onPrimary,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _continueNextUnfinished,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 9),
                      child: Text(
                        'Lanjut',
                        style: AppTypography.label(
                          size: 13,
                          weight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: colorScheme.onPrimary.withValues(alpha: 0.22),
                valueColor: AlwaysStoppedAnimation<Color>(
                  colorScheme.onPrimary,
                ),
              ),
            ),
            if (_isGuest) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  if (_settings.hapticEnabled) AppHaptics.light();
                  AuthGuard.showLoginPrompt(
                    context,
                    title: 'Progres Tidak Tersimpan',
                    message:
                        'Kamu sedang dalam mode Tamu. Kamu tetap bisa mencoba PR 13, namun progres tidak tersimpan permanen. Masuk untuk menyimpan progres harianmu.',
                    dismissLabel: 'Lanjut Tanpa Simpan',
                  );
                },
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: colorScheme.onPrimary.withValues(alpha: 0.85),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Mode Tamu: progres tidak tersimpan • Masuk',
                        style: AppTypography.body(
                          size: 11.5,
                          weight: FontWeight.w500,
                          color: colorScheme.onPrimary.withValues(alpha: 0.88),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompletedPill(ColorScheme colorScheme, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Selesai • ${count}x',
        style: AppTypography.label(
          size: 11.5,
          weight: FontWeight.w700,
          color: colorScheme.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    final totalCount = _pr13List.isNotEmpty ? _pr13List.length : 13;
    final completedCount = _pr13List.where((item) {
      final doa = Map<String, dynamic>.from(item);
      final title = (doa['title'] ?? '').toString();
      final count = _countsToday[title] ?? 0;
      return count >= _targetFor(doa);
    }).length;
    final progress =
        totalCount > 0 ? (completedCount / totalCount).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          'PR 13',
          style: AppTypography.title(
            size: 18,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: colorScheme.primary,
              ),
            )
          : RefreshIndicator(
              color: colorScheme.primary,
              onRefresh: _loadProgressToday,
              child: CustomScrollView(
                slivers: [
                  // ── Kartu Ringkas Progres Harian (Item Pertama, Tidak Menutupi PR-1..3)
                  SliverToBoxAdapter(
                    child: _buildProgressCard(
                      colorScheme,
                      completedCount,
                      totalCount,
                      progress,
                    ),
                  ),

                  // ── Daftar PR 13 (Borderless Editorial List) ───────────────
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 28),
                    sliver: SliverList.separated(
                      itemCount: _pr13List.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        thickness: 0.6,
                        indent: 20,
                        endIndent: 20,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                      itemBuilder: (context, index) {
                        final doa = Map<String, dynamic>.from(_pr13List[index]);
                        final prNumber = (doa['id'] as int?) ?? (index + 1);
                        final codeTitle =
                            (doa['title'] ?? 'PR-$prNumber').toString();
                        final target = _targetFor(doa);
                        final count = _countsToday[codeTitle] ?? 0;
                        final isCompleted = count >= target;

                        return InkWell(
                          onTap: () => _openDetail(doa, index: index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Pengamalan Rutin $prNumber',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.title(
                                      size: 16,
                                      weight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (isCompleted) ...[
                                  const SizedBox(width: 12),
                                  _buildCompletedPill(colorScheme, count),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'app_settings.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
import 'download_management_page.dart';
import 'main.dart'; // for buildSlideRoute
import 'utils/quran_text_helper.dart';
import 'utils/auth_guard.dart';
import 'theme/app_typography.dart';

class MurottalPage extends StatefulWidget {
  const MurottalPage({super.key});

  @override
  State<MurottalPage> createState() => _MurottalPageState();
}

class _MurottalPageState extends State<MurottalPage> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final AppSettings _settings = AppSettings();

  List<Map<String, dynamic>> _allSurahs = [];
  List<Map<String, dynamic>> _filteredSurahs = [];
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onAudioStateChanged);
    _loadSurahList();
    _audioService.addListener(_onAudioStateChanged);
    _checkConnectivityAndRedirect();
    _listenConnectivity();
  }

  @override
  void dispose() {
    _settings.removeListener(_onAudioStateChanged);
    _audioService.removeListener(_onAudioStateChanged);
    _connectivitySub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  StreamSubscription? _connectivitySub;

  Future<void> _checkConnectivityAndRedirect() async {
    final isOnline = await _audioService.isOnline();
    if (!isOnline && mounted) {
      final hasDownloads = await _audioService.getAllDownloadedSurahs();
      if (hasDownloads.isNotEmpty) {
        showTopNotification(
          context,
          'Mode Offline - Mengalihkan ke Unduhan Tersimpan',
          icon: Icons.wifi_off_rounded,
        );
        Navigator.pushReplacement(
          context,
          buildVerticalFadeRoute(const DownloadManagementPage()),
        );
      } else {
        showTopNotification(
          context,
          'Tidak ada koneksi internet dan belum ada unduhan offline',
          icon: Icons.wifi_off_rounded,
          bgColor: Colors.orangeAccent,
        );
      }
    }
  }

  void _listenConnectivity() {
    _connectivitySub = _audioService.connectivityStream.listen((resultList) {
      if (!mounted) return;
      final isOffline = resultList.isEmpty ||
          resultList.every((r) => r == ConnectivityResult.none);
      if (isOffline) {
        _checkConnectivityAndRedirect();
      }
    });
  }

  void _onAudioStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSurahList() async {
    try {
      final jsonStr = await rootBundle.loadString('assets/list_surah.json');
      final List<dynamic> list = json.decode(jsonStr);
      setState(() {
        _allSurahs = list.map((e) => Map<String, dynamic>.from(e)).toList();
        _filteredSurahs = List.from(_allSurahs);
      });
    } catch (e) {
      debugPrint('Error loading surah list: $e');
    }
  }

  void _onSearch(String query) {
    setState(() {
      _searchQuery = query;
      if (_searchQuery.trim().isEmpty) {
        _filteredSurahs = List.from(_allSurahs);
      } else {
        _filteredSurahs = _allSurahs.where((s) {
          final surahNum = int.tryParse(s['number']?.toString() ?? '') ?? 0;
          final surahName = (s['name'] ?? s['name_latin'] ?? '').toString();
          return matchesSurahQuery(surahNum, surahName, _searchQuery);
        }).toList();
      }
    });
  }

  void _openFullPlayer() {
    if (_audioService.isFullPlayerOpen) return; // Prevent double-open

    if (AppSettings().hapticEnabled) AppHaptics.light();

    // Hide mini player immediately before navigation starts
    _audioService.setFullPlayerOpen(true);

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const MurottalPlayerView(),
        transitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (_, animation, __, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0), // Slide up like Spotify player
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        },
      ),
    );
  }

  void _showQariPicker(BuildContext context) {
    if (AppSettings().hapticEnabled) AppHaptics.light();
    final currentQari = _audioService.selectedQari;
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Pilih Qari',
                  style: AppTypography.title(
                    size: 18,
                    weight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: MurottalAudioService.availableQaris.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      thickness: 0.6,
                      color: cs.outlineVariant.withValues(alpha: 0.25),
                    ),
                    itemBuilder: (context, index) {
                      final qari = MurottalAudioService.availableQaris[index];
                      final isSelected = currentQari.id == qari.id;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 4),
                        leading: ClipOval(
                          child: Image.asset(
                            qari.avatar,
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 42,
                              height: 42,
                              color: cs.surfaceContainerHighest,
                              child: Icon(
                                Icons.person_rounded,
                                size: 20,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          qari.name,
                          style: AppTypography.title(
                            size: 14.5,
                            weight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? cs.primary : cs.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          qari.country,
                          style: AppTypography.body(
                            size: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_rounded,
                                color: cs.primary, size: 22)
                            : null,
                        onTap: () {
                          if (AppSettings().hapticEnabled) {
                            AppHaptics.light();
                          }
                          _audioService.setQari(qari);
                          Navigator.pop(context);
                          setState(() {});
                          showTopNotification(
                            context,
                            'Qari diganti: ${qari.name}',
                            icon: Icons.person_rounded,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final currentSurah = _audioService.currentSurahNumber;
    final isAudioActive = currentSurah > 0;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header Ringkas (Back + Pill Search + Kelola Unduhan) ─────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colorScheme.onSurface,
                      size: 24,
                    ),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () {
                      if (AppSettings().hapticEnabled) {
                        AppHaptics.light();
                      }
                      Navigator.pop(context);
                    },
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: colorScheme.onSurfaceVariant,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: _onSearch,
                              cursorColor: colorScheme.primary,
                              style: AppTypography.body(
                                size: 14,
                                color: colorScheme.onSurface,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Cari surah...',
                                hintStyle: AppTypography.body(
                                  size: 14,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.7),
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                _onSearch('');
                              },
                              child: Icon(
                                Icons.close_rounded,
                                color: colorScheme.onSurfaceVariant,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: Icon(
                      Icons.download_done_rounded,
                      color: colorScheme.onSurfaceVariant,
                      size: 22,
                    ),
                    tooltip: 'Kelola Unduhan',
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () {
                      if (AppSettings().hapticEnabled) {
                        AppHaptics.light();
                      }
                      Navigator.push(
                        context,
                        buildVerticalFadeRoute(const DownloadManagementPage()),
                      );
                    },
                  ),
                ],
              ),
            ),

            // ── Konten Scroll: Kartu Qari + Daftar Surah Borderless ──────────
            Expanded(
              child: CustomScrollView(
                slivers: [
                  // Kartu Qari Saat Ini
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Material(
                        color: colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(22),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _showQariPicker(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                ClipOval(
                                  child: Image.asset(
                                    _audioService.selectedQari.avatar,
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 44,
                                      height: 44,
                                      color: colorScheme.surfaceContainerHighest,
                                      child: Icon(
                                        Icons.person_rounded,
                                        color: colorScheme.primary,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'QARI SAAT INI',
                                        style: AppTypography.label(
                                          size: 10.5,
                                          weight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _audioService.selectedQari.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.title(
                                          size: 15,
                                          weight: FontWeight.w700,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                      Text(
                                        _audioService.selectedQari.country,
                                        style: AppTypography.body(
                                          size: 12,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Ganti',
                                      style: AppTypography.label(
                                        size: 13,
                                        weight: FontWeight.w600,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: colorScheme.primary,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Label Tunggal: DAFTAR SURAH
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Text(
                        'DAFTAR SURAH',
                        style: AppTypography.label(
                          size: 11,
                          weight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                  ),

                  // Daftar Surah Borderless
                  SliverPadding(
                    padding: EdgeInsets.only(bottom: isAudioActive ? 92 : 28),
                    sliver: SliverList.separated(
                      itemCount: _filteredSurahs.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        thickness: 0.6,
                        indent: 64,
                        endIndent: 20,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                      itemBuilder: (context, index) {
                        final surah = _filteredSurahs[index];
                        return _buildSurahTile(surah, colorScheme);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Surah List Tile (Borderless Editorial) ────────────────────────────────

  Widget _buildSurahTile(
      Map<String, dynamic> surah, ColorScheme colorScheme) {
    final sNum = surah['number'] as int;
    final nameLatin = getIndonesianSurahName(sNum, surah['name'] as String);
    final revelation = surah['revelation'] as String? ?? 'Makkiyah';
    final ayahCount = surah['numberOfAyahs'] as int? ?? 7;

    final isCurrent = _audioService.currentSurahNumber == sNum;
    final isPlaying = isCurrent && _audioService.isPlaying;
    final isDownloaded = _audioService.downloadedSurahs.contains(sNum);
    final isDownloading = _audioService.downloadProgress.containsKey(sNum);
    final downloadProgress = _audioService.downloadProgress[sNum] ?? 0.0;

    return InkWell(
      onTap: () {
        if (AppSettings().hapticEnabled) AppHaptics.light();
        if (isCurrent) {
          _openFullPlayer();
        } else {
          _audioService.playSurah(
            surahNumber: sNum,
            surahName: nameLatin,
            initialAyah: 1,
          );
          _openFullPlayer();
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            // Nomor surah polos
            SizedBox(
              width: 32,
              child: Text(
                sNum.toString(),
                style: AppTypography.title(
                  size: 14,
                  weight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Info Surah
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    nameLatin,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title(
                      size: 16,
                      weight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: isCurrent
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$revelation • $ayahCount Ayat',
                    style: AppTypography.body(
                      size: 12,
                      weight: FontWeight.w400,
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),

            // Tombol Unduh Minimalis (tanpa lingkaran border)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: isDownloading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        value: downloadProgress,
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    )
                  : Icon(
                      isDownloaded
                          ? Icons.check_rounded
                          : Icons.arrow_downward_rounded,
                      color: isDownloaded
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.7),
                      size: 20,
                    ),
              onPressed: () async {
                if (!AuthGuard.requireLogin(context)) return;
                if (AppSettings().hapticEnabled) AppHaptics.light();
                if (isDownloaded) {
                  showTopNotification(
                    context,
                    'Surah $nameLatin sudah tersimpan offline (${_audioService.selectedQari.name})',
                    icon: Icons.check_circle_rounded,
                  );
                } else if (!isDownloading) {
                  final online = await _audioService.isOnline();
                  if (!online && context.mounted) {
                    showTopNotification(
                      context,
                      'Tidak ada internet untuk mengunduh audio',
                      icon: Icons.wifi_off_rounded,
                      bgColor: Colors.orangeAccent,
                    );
                    return;
                  }
                  if (context.mounted) {
                    showTopNotification(
                      context,
                      'Mengunduh Surah $nameLatin (${_audioService.selectedQari.name})...',
                      icon: Icons.download_rounded,
                    );
                  }
                  await _audioService.downloadSurah(sNum, ayahCount);
                  if (context.mounted && _audioService.lastError == null) {
                    showTopNotification(
                      context,
                      'Surah $nameLatin berhasil disimpan offline!',
                      icon: Icons.check_circle_rounded,
                    );
                  }
                }
              },
            ),
            const SizedBox(width: 6),

            // Tombol Play Bulat 36x36
            Material(
              color: isPlaying
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  if (isCurrent) {
                    _audioService.togglePlayPause();
                  } else {
                    _audioService.playSurah(
                      surahNumber: sNum,
                      surahName: nameLatin,
                      initialAyah: 1,
                    );
                    _openFullPlayer();
                  }
                },
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: isPlaying
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'app_settings.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
import 'download_management_page.dart';
import 'widgets/top_notification.dart';
import 'main.dart'; // for buildSlideRoute
import 'utils/search_helper.dart';

class MurottalPage extends StatefulWidget {
  const MurottalPage({super.key});

  @override
  State<MurottalPage> createState() => _MurottalPageState();
}

class _MurottalPageState extends State<MurottalPage> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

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
          buildSlideRoute(const DownloadManagementPage()),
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
      final isOffline = resultList.isEmpty || resultList.every((r) => r == ConnectivityResult.none);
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
          return SearchHelper.matchesSurah(
            _searchQuery,
            surahNumber: surahNum,
            surahName: surahName,
          );
        }).toList();
      }
    });
  }

  void _openFullPlayer() {
    if (_audioService.isFullPlayerOpen) return; // Prevent double-open

    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();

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
            ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentSurah = _audioService.currentSurahNumber;
    final isAudioActive = currentSurah > 0;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
            Navigator.pop(context);
          },
        ),
        title: const Text(
          'Murottal Al-Qur\'an',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.download_done_rounded, color: sageColor, size: 22),
            tooltip: 'Kelola Unduhan',
            onPressed: () {
              if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
              Navigator.push(context, buildSlideRoute(const DownloadManagementPage()));
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // 1. Search Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(23),
                      border: Border.all(
                        color: _settings.isDarkMode
                            ? sageColor.withOpacity(0.2)
                            : const Color(0xFFE2E0D8),
                      ),
                      boxShadow: _settings.isDarkMode
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: sageColor, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: _onSearch,
                            style: TextStyle(color: textColor, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Cari surat (Al-Kahf, Yasin, 67)...',
                              hintStyle: TextStyle(
                                color: _settings.isDarkMode
                                    ? Colors.white38
                                    : const Color(0xFF7A7F75),
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                              isDense: true,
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
                              color: _settings.isDarkMode
                                  ? Colors.white54
                                  : const Color(0xFF6B7066),
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Surah List Count Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '114 SURAT LENGKAP',
                        style: TextStyle(
                          color: _settings.isDarkMode
                              ? Colors.white54
                              : const Color(0xFF6B7066),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '${_filteredSurahs.length} Surat',
                        style: TextStyle(
                          color: sageColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Surah List Items
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, isAudioActive ? 90 : 30),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final surah = _filteredSurahs[index];
                      return _buildSurahTile(surah, index);
                    },
                    childCount: _filteredSurahs.length,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }



  // ─── Surah List Tile ───────────────────────────────────────────────────────

  Widget _buildSurahTile(Map<String, dynamic> surah, int index) {
    final sNum = surah['number'] as int;
    final nameLatin = surah['name'] as String;
    final revelation = surah['revelation'] as String? ?? 'Makkiyah';
    final ayahCount = surah['numberOfAyahs'] as int? ?? 7;

    final isCurrent = _audioService.currentSurahNumber == sNum;
    final isPlaying = isCurrent && _audioService.isPlaying;
    final isDownloaded = _audioService.downloadedSurahs.contains(sNum);
    final isDownloading = _audioService.downloadProgress.containsKey(sNum);
    final downloadProgress = _audioService.downloadProgress[sNum] ?? 0.0;
    final isDark = _settings.isDarkMode;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isCurrent
            ? (isDark ? surfaceColor : const Color(0xFFEAF5EE))
            : surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent
              ? sageColor
              : (isDark ? Colors.white10 : const Color(0xFFE8E7E0)),
          width: isCurrent ? 1.4 : 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Surah Number Badge
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? sageColor
                        : (isDark ? surfaceColor : const Color(0xFFF2F5F3)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCurrent
                          ? Colors.transparent
                          : (isDark ? sageColor.withOpacity(0.25) : const Color(0xFFD6E4DB)),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      sNum.toString(),
                      style: TextStyle(
                        color: isCurrent
                            ? (isDark ? const Color(0xFF1A1C19) : Colors.white)
                            : sageColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Surah Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              nameLatin,
                              style: TextStyle(
                                color: isCurrent ? sageColor : textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isPlaying) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.graphic_eq_rounded, color: sageColor, size: 16),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$revelation • $ayahCount Ayat',
                        style: TextStyle(
                          color: isDark ? Colors.white54 : const Color(0xFF5A5F56),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                // Download Button
                IconButton(
                  icon: isDownloading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: downloadProgress,
                            strokeWidth: 2,
                            color: sageColor,
                          ),
                        )
                      : Icon(
                          isDownloaded
                              ? Icons.check_circle_rounded
                              : Icons.arrow_circle_down_outlined,
                          color: isDownloaded
                              ? sageColor
                              : (isDark ? Colors.white38 : const Color(0xFF7A7F75)),
                          size: 22,
                        ),
                  onPressed: () async {
                    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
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

                // Play / Pause Icon Button
                IconButton(
                  icon: Icon(
                    isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                    color: isCurrent
                        ? sageColor
                        : (isDark ? Colors.white70 : const Color(0xFF333830)),
                    size: 32,
                  ),
                  onPressed: () {
                    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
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
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 200.ms, delay: (index * 25).clamp(0, 300).ms)
        .slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic);
  }
}

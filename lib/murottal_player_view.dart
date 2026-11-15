import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:video_player/video_player.dart';
import 'app_settings.dart';
import 'login_page.dart';
import 'main.dart';
import 'murottal_audio_service.dart';
import 'murottal_cover_service.dart';
import 'quick_access_service.dart';
import 'widgets/top_notification.dart';

class MurottalPlayerView extends StatefulWidget {
  const MurottalPlayerView({super.key});

  @override
  State<MurottalPlayerView> createState() => _MurottalPlayerViewState();
}

class _MurottalPlayerViewState extends State<MurottalPlayerView> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final QuickAccessService _quickAccess = QuickAccessService();
  final ScrollController _lyricsScrollCtrl = ScrollController();
  final Map<int, GlobalKey> _ayahKeys = {};
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;
  bool get isDark => _settings.isDarkMode;

  /// 0 = Normal / Video Murottal
  /// 1 = Mode Baca 1x (Video Transparan terlihat di belakang)
  /// 2 = Mode Baca 2x (Solid / Full Baca Tanpa Video)
  int _lyricsMode = 0;
  int _lastAyahIndex = -1;
  int _lastSurahNumber = -1;

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  @override
  void initState() {
    super.initState();
    _lastSurahNumber = _audioService.currentSurahNumber;
    _lastAyahIndex = _audioService.currentAyahNumber;
    _audioService.setFullPlayerOpen(true);
    _audioService.addListener(_onAudioUpdate);
    _quickAccess.addListener(_onQuickAccessUpdate);
    _settings.addListener(_onSettingsUpdate);
    _scrollToActiveAyah(_audioService.currentAyahNumber, delayMs: 300);
    _initVideoBackground();
  }

  void _onSettingsUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _initVideoBackground() async {
    try {
      _videoController = VideoPlayerController.asset('assets/videos/murotal/pemandangan1.mp4');
      await _videoController!.initialize();
      _videoController!.setLooping(true);
      _videoController!.setVolume(0.0); // Mute video audio
      _videoController!.play();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('[MurottalPlayerView] Video init error: $e');
    }
  }

  @override
  void dispose() {
    _videoController?.pause();
    _videoController?.dispose();
    _audioService.setFullPlayerOpen(false);
    _audioService.removeListener(_onAudioUpdate);
    _quickAccess.removeListener(_onQuickAccessUpdate);
    _settings.removeListener(_onSettingsUpdate);
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

  void _onAudioUpdate() {
    if (!mounted) return;
    setState(() {});

    final currentSurah = _audioService.currentSurahNumber;
    final currentAyah = _audioService.currentAyahNumber;

    if (currentSurah != _lastSurahNumber) {
      _lastSurahNumber = currentSurah;
      _ayahKeys.clear();
      _lastAyahIndex = currentAyah;
      if (_lyricsMode > 0) {
        if (_lyricsScrollCtrl.hasClients) {
          _lyricsScrollCtrl.jumpTo(0);
        }
        _scrollToActiveAyah(currentAyah, delayMs: 200);
      }
    } else if (currentAyah != _lastAyahIndex && _lyricsMode > 0) {
      _lastAyahIndex = currentAyah;
      _scrollToActiveAyah(currentAyah);
    }
  }

  void _onQuickAccessUpdate() {
    if (mounted) setState(() {});
  }

  void _scrollToActiveAyah(int ayah, {int delayMs = 50}) {
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      final key = _ayahKeys[ayah];
      if (key?.currentContext != null) {
        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
          alignment: 0.35,
        );
      }
    });
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  bool _checkLogin(String featureName) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      if (AppSettings().hapticEnabled) HapticFeedback.heavyImpact();
      _showLoginRequiredDialog(featureName);
      return false;
    }
    return true;
  }

  void _showLoginRequiredDialog(String featureName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline_rounded, color: Colors.amberAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              'Perlu Login',
              style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Harap login terlebih dahulu untuk menggunakan fitur $featureName.',
          style: TextStyle(color: isDark ? Colors.white70 : const Color(0xFF5A5F56), fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Nanti Saja', style: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888B84))),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(context, buildSlideRoute(const LoginPage()));
            },
            style: FilledButton.styleFrom(
              backgroundColor: sageColor,
              foregroundColor: isDark ? const Color(0xFF1A1C19) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Login Sekarang', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentSurah = _audioService.currentSurahNumber;
    final surahName = _audioService.currentSurahName;
    final qari = _audioService.selectedQari;
    final isDownloaded = _audioService.downloadedSurahs.contains(currentSurah);
    final isDownloading = _audioService.downloadProgress.containsKey(currentSurah);

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. Fullscreen Background Video (Active in Mode 0 and Mode 1) ──
          if (_lyricsMode != 2) _buildBackgroundVideo(currentSurah),

          // ── 2. Cinematic Gradient Overlay ──
          if (_lyricsMode != 2)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.5),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.4),
                    Colors.black.withValues(alpha: 0.85),
                    Colors.black.withValues(alpha: 0.95),
                  ],
                  stops: const [0.0, 0.22, 0.55, 0.80, 1.0],
                ),
              ),
            ),

          // ── 3. Foreground UI ──
          SafeArea(
            child: Column(
              children: [
                // Top Navigation Bar
                _buildTopBar(context, surahName, qari, isDownloaded, isDownloading),

                // Error Banner
                if (_audioService.lastError != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _audioService.lastError!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 11),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Center Content: Mode 0 (Open Video), Mode 1 (Transparent Lyrics), Mode 2 (Full Solid Lyrics)
                Expanded(
                  child: _lyricsMode == 0
                      ? const SizedBox.expand()
                      : _buildLiveLyricsView(isTransparent: _lyricsMode == 1),
                ),

                // Bottom Floating Player Controls
                _buildMatchingBottomPlayer(currentSurah, surahName, qari),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Background Video Widget ──────────────────────────────────────────────

  Widget _buildBackgroundVideo(int currentSurah) {
    if (_videoController != null && _isVideoInitialized && _videoController!.value.isInitialized) {
      final size = _videoController!.value.size;
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.width > 0 ? size.width : 1080,
            height: size.height > 0 ? size.height : 1920,
            child: VideoPlayer(_videoController!),
          ),
        ),
      );
    }

    return MurottalCoverWidget(
      surahNumber: currentSurah,
      size: double.infinity,
      borderRadius: 0,
      fit: BoxFit.cover,
    );
  }

  // ─── Top Bar ──────────────────────────────────────────────────────────────

  Widget _buildTopBar(
    BuildContext context,
    String surahName,
    QariInfo qari,
    bool isDownloaded,
    bool isDownloading,
  ) {
    final isLightSolid = _lyricsMode == 2 && !isDark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Minimize Button
          GestureDetector(
            onTap: () {
              if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isLightSolid
                    ? surfaceColor
                    : Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
                border: isLightSolid
                    ? Border.all(color: const Color(0xFFE2E0D8))
                    : null,
                boxShadow: isLightSolid
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 26,
                color: isLightSolid ? textColor : Colors.white,
              ),
            ),
          ),

          // Title
          Column(
            children: [
              Text(
                'MEMUTAR DARI MUROTTAL',
                style: TextStyle(
                  color: isLightSolid ? sageColor : sageColor.withValues(alpha: 0.9),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                surahName.isNotEmpty ? surahName : 'Murottal Al-Qur\'an',
                style: TextStyle(
                  color: isLightSolid ? textColor : Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),

          // Download / Offline Action (Requires Login)
          GestureDetector(
            onTap: () {
              if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
              if (!_checkLogin('Unduh Audio Offline')) return;

              if (isDownloaded) {
                _showDeleteDownloadDialog();
              } else if (!isDownloading && _audioService.currentSurahNumber > 0) {
                showTopNotification(
                  context,
                  'Mulai mengunduh audio surat...',
                  icon: Icons.download_rounded,
                );
                _audioService.downloadSurah(
                  _audioService.currentSurahNumber,
                  _audioService.totalAyahs,
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isLightSolid
                    ? surfaceColor
                    : Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
                border: isLightSolid
                    ? Border.all(color: const Color(0xFFE2E0D8))
                    : null,
                boxShadow: isLightSolid
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: isDownloading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        value: _audioService.downloadProgress[_audioService.currentSurahNumber],
                        strokeWidth: 2,
                        color: sageColor,
                      ),
                    )
                  : Icon(
                      isDownloaded ? Icons.check_circle_rounded : Icons.arrow_circle_down_outlined,
                      color: isDownloaded
                          ? sageColor
                          : (isLightSolid ? textColor : Colors.white),
                      size: 22,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Live Lyrics View ─────────────────────────────────────────────────────

  Widget _buildLiveLyricsView({required bool isTransparent}) {
    final ayahs = _audioService.activeSurahAyahs;
    final currentAyah = _audioService.currentAyahNumber;
    final isLightSolid = !isTransparent && !isDark;

    if (ayahs.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: sageColor),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isTransparent
            ? Colors.black.withValues(alpha: 0.55)
            : (isDark ? surfaceColor : Colors.white),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isTransparent
              ? Colors.white.withValues(alpha: 0.18)
              : (isDark ? sageColor.withValues(alpha: 0.25) : const Color(0xFFE8E7E0)),
          width: 1.2,
        ),
        boxShadow: isLightSolid
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          ShaderMask(
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                ],
                stops: [0.0, 0.08, 0.92, 1.0],
              ).createShader(bounds);
            },
            blendMode: BlendMode.dstIn,
            child: ListView.builder(
              controller: _lyricsScrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
              itemCount: ayahs.length,
              itemBuilder: (context, index) {
                final item = ayahs[index];
                final ayahNum = item['ayah'] as int;
                final arabText = item['arab'] as String;
                final transText = item['translation'] as String;
                final isActive = currentAyah == ayahNum;

                final key = _ayahKeys.putIfAbsent(ayahNum, () => GlobalKey());

                // Theme color resolution for lyrics
                Color activeItemBg;
                Color activeItemBorder;
                Color arabColor;
                Color transColor;

                if (isTransparent) {
                  activeItemBg = sageColor.withValues(alpha: 0.2);
                  activeItemBorder = sageColor.withValues(alpha: 0.5);
                  arabColor = Colors.white;
                  transColor = Colors.white.withValues(alpha: 0.95);
                } else if (isDark) {
                  activeItemBg = sageColor.withValues(alpha: 0.15);
                  activeItemBorder = sageColor.withValues(alpha: 0.4);
                  arabColor = Colors.white;
                  transColor = Colors.white.withValues(alpha: 0.9);
                } else {
                  activeItemBg = const Color(0xFFE8F4EC);
                  activeItemBorder = const Color(0xFF98CBB0);
                  arabColor = const Color(0xFF141713);
                  transColor = const Color(0xFF2B3029);
                }

                return GestureDetector(
                  key: key,
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                    _audioService.jumpToAyah(ayahNum);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? activeItemBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive ? activeItemBorder : Colors.transparent,
                        width: 1.0,
                      ),
                    ),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 350),
                      opacity: isActive ? 1.0 : (isLightSolid ? 0.45 : 0.35),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isActive)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: sageColor,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      'Ayat $ayahNum',
                                      style: TextStyle(
                                        color: isDark ? const Color(0xFF1A1C19) : Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.graphic_eq_rounded, color: sageColor, size: 16),
                                ],
                              ),
                            ),
                          Text(
                            arabText,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'LPMQ',
                              fontSize: isActive ? 26 : 20,
                              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                              height: 2.1,
                              color: arabColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            transText,
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: isActive ? 14.5 : 13,
                              height: 1.45,
                              color: transColor,
                              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Close button in lyrics view
          Positioned(
            top: 10,
            right: 14,
            child: GestureDetector(
              onTap: () {
                if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                setState(() => _lyricsMode = 0);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isLightSolid
                      ? const Color(0xFFF2F0EB)
                      : Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isLightSolid
                        ? const Color(0xFFDDD9D0)
                        : Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: isLightSolid ? textColor : Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Tutup',
                      style: TextStyle(
                        color: isLightSolid ? textColor : Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Bottom Floating Player Section ───────────────────────────────────────

  Widget _buildMatchingBottomPlayer(int currentSurah, String surahName, QariInfo qari) {
    final position = _audioService.position;
    final duration = _audioService.duration;
    final isPlaying = _audioService.isPlaying;
    final isBuffering = _audioService.isBuffering;
    final loopMode = _audioService.loopMode;

    final isLightSolid = _lyricsMode == 2 && !isDark;

    final maxVal = duration.inMilliseconds.toDouble();
    final currVal = position.inMilliseconds.toDouble().clamp(0.0, maxVal > 0 ? maxVal : 1.0);

    final remainingDuration = duration > position ? duration - position : Duration.zero;

    final surahId = 'surah_$currentSurah';
    final isQuickAccess = _quickAccess.hasItem(surahId);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Row 1: Qari Avatar + Surah Name + Tambahkan ke Quick Access ──
          Row(
            children: [
              // Small Circular Avatar
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isLightSolid
                        ? const Color(0xFFDDD9D0)
                        : Colors.white.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isLightSolid ? 0.08 : 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: MurottalCoverWidget(
                    surahNumber: currentSurah,
                    size: 48,
                    borderRadius: 0,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Title & Qari
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surahName.isNotEmpty ? surahName : 'Al-Baqarah',
                      style: TextStyle(
                        color: isLightSolid ? textColor : Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      qari.name,
                      style: TextStyle(
                        color: isLightSolid
                            ? const Color(0xFF5A5F56)
                            : Colors.white.withValues(alpha: 0.75),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Quick Access Button (Star icon, requires login)
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  if (!_checkLogin('Quick Access')) return;

                  if (isQuickAccess) {
                    _quickAccess.removeItem(surahId);
                    showTopNotification(
                      context,
                      'Dihapus dari Quick Access',
                      icon: Icons.bookmark_remove_rounded,
                    );
                  } else {
                    _quickAccess.addItem(QuickAccessItem(
                      id: surahId,
                      title: surahName,
                      type: 'surah',
                      data: {
                        'surahNumber': currentSurah,
                        'surahName': surahName,
                      },
                    ));
                    showTopNotification(
                      context,
                      'Ditambahkan ke Quick Access',
                      icon: Icons.bookmark_add_rounded,
                    );
                  }
                  setState(() {});
                },
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isLightSolid
                        ? (isQuickAccess
                            ? sageColor.withValues(alpha: 0.15)
                            : surfaceColor)
                        : (isQuickAccess
                            ? sageColor.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.18)),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isQuickAccess
                          ? sageColor
                          : (isLightSolid
                              ? const Color(0xFFDDD9D0)
                              : Colors.white.withValues(alpha: 0.3)),
                      width: 1.2,
                    ),
                    boxShadow: isLightSolid
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isQuickAccess ? Icons.star_rounded : Icons.star_border_rounded,
                    color: isQuickAccess
                        ? Colors.amberAccent
                        : (isLightSolid ? textColor : Colors.white),
                    size: 24,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ── Row 2: Speed + Previous + Play/Pause + Next + Loop Mode ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1x Speed
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  _showSpeedPicker();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    '${_audioService.playbackSpeed}x',
                    style: TextStyle(
                      color: isLightSolid
                          ? textColor
                          : Colors.white.withValues(alpha: 0.85),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              // Previous
              IconButton(
                icon: const Icon(Icons.fast_rewind_rounded, size: 38),
                color: isLightSolid ? textColor : Colors.white,
                onPressed: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  _audioService.previousAyah();
                },
              ),

              // Big Center Play / Pause
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  _audioService.togglePlayPause();
                },
                child: Container(
                  width: 60,
                  height: 60,
                  alignment: Alignment.center,
                  decoration: isLightSolid
                      ? BoxDecoration(
                          color: sageColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: sageColor.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        )
                      : null,
                  child: isBuffering
                      ? SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 3,
                          ),
                        )
                      : Icon(
                          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: isLightSolid ? 36 : 52,
                        ),
                ),
              ),

              // Next
              IconButton(
                icon: const Icon(Icons.fast_forward_rounded, size: 38),
                color: isLightSolid ? textColor : Colors.white,
                onPressed: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  _audioService.nextAyah();
                },
              ),

              // Loop Mode Button
              IconButton(
                icon: Icon(
                  loopMode == MurottalLoopMode.loopAyah
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  size: 26,
                  color: loopMode != MurottalLoopMode.off
                      ? sageColor
                      : (isLightSolid
                          ? const Color(0xFF7A7F75)
                          : Colors.white.withValues(alpha: 0.8)),
                ),
                onPressed: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  _audioService.toggleLoopMode();
                  _showLoopModeToast();
                },
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── Row 3: Progress Slider ──
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.5,
              activeTrackColor: isLightSolid ? sageColor : Colors.white,
              inactiveTrackColor: isLightSolid
                  ? const Color(0xFFE2E0D8)
                  : Colors.white.withValues(alpha: 0.25),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              thumbColor: isLightSolid ? sageColor : Colors.white,
              overlayColor: isLightSolid
                  ? sageColor.withValues(alpha: 0.15)
                  : Colors.white.withValues(alpha: 0.15),
            ),
            child: Slider(
              value: currVal,
              max: maxVal > 0 ? maxVal : 1.0,
              onChanged: (val) {
                _audioService.seek(Duration(milliseconds: val.toInt()));
              },
            ),
          ),

          // ── Row 4: Timestamps ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(position),
                  style: TextStyle(
                    color: isLightSolid
                        ? const Color(0xFF63685F)
                        : Colors.white.withValues(alpha: 0.75),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '-${_formatDuration(remainingDuration)}',
                  style: TextStyle(
                    color: isLightSolid
                        ? const Color(0xFF63685F)
                        : Colors.white.withValues(alpha: 0.75),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ── Row 5: Bottom Dock (Symmetrical Icons & Centered Qaf with Badge) ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // 1. Volume
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.volume_up_outlined, size: 24),
                  color: isLightSolid ? textColor : Colors.white.withValues(alpha: 0.85),
                  onPressed: _showVolumeSlider,
                ),
              ),

              // 2. Quran / Lyrics (Arabic Qaf) - Perfectly Centered with Mode Pill
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                  setState(() {
                    _lyricsMode = (_lyricsMode + 1) % 3;
                  });
                  String toastMsg = '';
                  if (_lyricsMode == 1) {
                    toastMsg = 'Mode Baca 1x (Video Transparan)';
                  } else if (_lyricsMode == 2) {
                    toastMsg = 'Mode Baca 2x (Lirik Penuh)';
                  } else {
                    toastMsg = 'Mode Video Murottal';
                  }
                  showTopNotification(context, toastMsg, icon: Icons.menu_book_rounded);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isLightSolid
                        ? (_lyricsMode > 0
                            ? sageColor.withValues(alpha: 0.15)
                            : surfaceColor)
                        : (_lyricsMode > 0
                            ? sageColor.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.08)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _lyricsMode > 0
                          ? sageColor
                          : (isLightSolid
                              ? const Color(0xFFDDD9D0)
                              : Colors.transparent),
                      width: 1.2,
                    ),
                    boxShadow: isLightSolid
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Centered Arabic Qaf glyph
                        Center(
                          child: Transform.translate(
                            offset: const Offset(0, -2.5),
                            child: Text(
                              'ق',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'LPMQ',
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                height: 1.0,
                                color: _lyricsMode > 0
                                    ? sageColor
                                    : (isLightSolid ? textColor : Colors.white.withValues(alpha: 0.85)),
                              ),
                            ),
                          ),
                        ),

                        // Small state badge in top-right corner (never overlaps the center Qaf glyph)
                        if (_lyricsMode > 0)
                          Positioned(
                            top: -4,
                            right: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: sageColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isLightSolid ? surfaceColor : bgColor,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isLightSolid ? 0.15 : 0.35),
                                    blurRadius: 3,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                _lyricsMode == 1 ? '1x' : '2x',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFF1A1C19) : Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // 3. Cast / Audio Output
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.podcasts_rounded, size: 24),
                  color: isLightSolid ? textColor : Colors.white.withValues(alpha: 0.85),
                  onPressed: () {
                    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                    showTopNotification(
                      context,
                      'Koneksi Audio: Speaker Internal Perangkat',
                      icon: Icons.speaker_rounded,
                    );
                  },
                ),
              ),

              // 4. Pilih Qori
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Pilih Qari',
                  icon: const Icon(Icons.record_voice_over_rounded, size: 24),
                  color: isLightSolid ? textColor : Colors.white.withValues(alpha: 0.85),
                  onPressed: _showQariPickerModal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  // ─── Dialogs & Modals ─────────────────────────────────────────────────────

  void _showQariPickerModal() {
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final currentQari = _audioService.selectedQari;
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.45,
          maxChildSize: 0.88,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : const Color(0xFFD0CEC5),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Icon(Icons.record_voice_over_rounded, color: sageColor, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'Pilih Qari / Syekh',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: MurottalAudioService.availableQaris.length,
                      separatorBuilder: (_, __) => Divider(
                        color: isDark ? Colors.white10 : const Color(0xFFEEECE5),
                        height: 1,
                      ),
                      itemBuilder: (context, index) {
                        final qari = MurottalAudioService.availableQaris[index];
                        final isSelected = currentQari.id == qari.id;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? sageColor
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : const Color(0xFFF0EFEA)),
                              border: Border.all(
                                color: isSelected
                                    ? sageColor
                                    : (isDark ? Colors.white24 : const Color(0xFFE0DED7)),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.person_rounded,
                                color: isSelected
                                    ? (isDark ? Colors.black : Colors.white)
                                    : (isDark ? Colors.white70 : const Color(0xFF5A5F56)),
                                size: 22,
                              ),
                            ),
                          ),
                          title: Text(
                            qari.name,
                            style: TextStyle(
                              color: isSelected ? sageColor : textColor,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            qari.country,
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.5)
                                  : const Color(0xFF6B7066),
                              fontSize: 12,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_circle_rounded, color: sageColor, size: 22)
                              : null,
                          onTap: () {
                            if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                            _audioService.setQari(qari);
                            Navigator.pop(context);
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
            );
          },
        );
      },
    );
  }

  void _showVolumeSlider() {
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        double currentVol = 1.0;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.volume_up_rounded, color: sageColor),
                      const SizedBox(width: 12),
                      Text(
                        'Volume Audio',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: sageColor,
                      thumbColor: sageColor,
                      inactiveTrackColor: isDark ? Colors.white12 : const Color(0xFFE2E0D8),
                    ),
                    child: Slider(
                      value: currentVol,
                      onChanged: (val) {
                        setModalState(() => currentVol = val);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showLoopModeToast() {
    String msg = '';
    IconData icon = Icons.repeat_rounded;
    switch (_audioService.loopMode) {
      case MurottalLoopMode.off:
        msg = 'Pengulangan: Mati';
        icon = Icons.repeat_rounded;
        break;
      case MurottalLoopMode.loopSurah:
        msg = 'Mode Ulang: Seluruh Surat';
        icon = Icons.repeat_rounded;
        break;
      case MurottalLoopMode.loopAyah:
        msg = 'Mode Ulang: 1 Ayat (Mode Hafalan)';
        icon = Icons.repeat_one_rounded;
        break;
    }

    showTopNotification(
      context,
      msg,
      icon: icon,
    );
  }

  void _showSpeedPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final speeds = [0.75, 1.0, 1.25, 1.5];
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Kecepatan Bacaan',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: speeds.map((s) {
                  final isSelected = _audioService.playbackSpeed == s;
                  return GestureDetector(
                    onTap: () {
                      _audioService.setPlaybackSpeed(s);
                      Navigator.pop(context);
                      showTopNotification(
                        context,
                        'Kecepatan bacaan: ${s}x',
                        icon: Icons.speed_rounded,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? sageColor
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : const Color(0xFFF0EFEA)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? sageColor
                              : (isDark ? Colors.transparent : const Color(0xFFE2E0D8)),
                        ),
                      ),
                      child: Text(
                        '${s}x',
                        style: TextStyle(
                          color: isSelected
                              ? (isDark ? Colors.black : Colors.white)
                              : textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showDeleteDownloadDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Hapus Audio Offline?',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Audio surat ini akan dihapus dari penyimpanan HP. Kamu tetap bisa mendengarkannya secara online.',
          style: TextStyle(
            color: isDark ? Colors.white70 : const Color(0xFF5A5F56),
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Batal',
              style: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888B84)),
            ),
          ),
          TextButton(
            onPressed: () {
              _audioService.deleteDownloadedSurah(_audioService.currentSurahNumber);
              Navigator.pop(context);
              showTopNotification(
                context,
                'Audio surat berhasil dihapus dari penyimpanan',
                icon: Icons.delete_outline_rounded,
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Hapus', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}



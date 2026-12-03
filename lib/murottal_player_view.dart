import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_settings.dart';
import 'login_page.dart';
import 'main.dart';
import 'murottal_audio_service.dart';
import 'utils/auth_guard.dart';

class MurottalPlayerView extends StatefulWidget {
  const MurottalPlayerView({super.key});

  @override
  State<MurottalPlayerView> createState() => _MurottalPlayerViewState();
}

class _MurottalPlayerViewState extends State<MurottalPlayerView> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final ScrollController _lyricsScrollCtrl = ScrollController();
  final Map<int, GlobalKey> _ayahKeys = {};
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;
  bool get isDark => _settings.isDarkMode;

  /// 0 = Mode Foto Syekh (Fokus Audio)
  /// 1 = Mode Lirik / Bacaan Surah
  int _lyricsMode = 0;
  int _lastAyahIndex = -1;
  int _lastSurahNumber = -1;

  double _dragOffsetY = 0.0;
  bool _isDragging = false;

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (details.primaryDelta != null) {
      final newOffset = _dragOffsetY + details.primaryDelta!;
      if (newOffset >= 0) {
        setState(() {
          _dragOffsetY = newOffset;
          _isDragging = true;
        });
      }
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffsetY > 110 || velocity > 450) {
      if (AppSettings().hapticEnabled) AppHaptics.light();
      Navigator.of(context).pop();
    } else {
      setState(() {
        _dragOffsetY = 0.0;
        _isDragging = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _lastSurahNumber = _audioService.currentSurahNumber;
    _lastAyahIndex = _audioService.currentAyahNumber;
    _audioService.setFullPlayerOpen(true);
    _audioService.addListener(_onAudioUpdate);
    _settings.addListener(_onSettingsUpdate);
    _scrollToActiveAyah(_audioService.currentAyahNumber, delayMs: 300);
  }

  void _onSettingsUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _audioService.setFullPlayerOpen(false);
    _audioService.removeListener(_onAudioUpdate);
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
    return AuthGuard.requireLogin(context);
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
              Navigator.push(context, buildFadeRoute(const LoginPage()));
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

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: GestureDetector(
          onVerticalDragUpdate: _lyricsMode == 0 ? _onVerticalDragUpdate : null,
          onVerticalDragEnd: _lyricsMode == 0 ? _onVerticalDragEnd : null,
          behavior: HitTestBehavior.translucent,
          child: AnimatedContainer(
            duration: _isDragging ? Duration.zero : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, _dragOffsetY, 0),
            child: Column(
              children: [
                // Top Navigation Bar (tanpa drag handle redundan)
                GestureDetector(
                  onVerticalDragUpdate: _onVerticalDragUpdate,
                  onVerticalDragEnd: _onVerticalDragEnd,
                  behavior: HitTestBehavior.translucent,
                  child: _buildTopBar(context, surahName, qari),
                ),

                // Error Banner
                if (_audioService.lastError != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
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

                // Center Content: Mode 0 (Hero Album Cover Syekh), Mode 1 (Lirik / Teks)
                Expanded(
                  child: _lyricsMode == 0
                      ? _buildMode0ArtView(currentSurah, surahName, qari)
                      : _buildLiveLyricsView(),
                ),

                // Bottom Floating Player Controls
                _buildMatchingBottomPlayer(currentSurah, surahName, qari),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Mode 0: Hero Album Art Photo View ────────────────────────────────────

  Widget _buildMode0ArtView(int currentSurah, String surahName, QariInfo qari) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Hero Syeikh Portrait Card (Center Album Cover with soft shadow, borderless)
              Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Image.asset(
                    qari.avatar,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: isDark ? const Color(0xFF1E2822) : const Color(0xFFE0E5DF),
                      child: Icon(
                        Icons.person_rounded,
                        size: 64,
                        color: isDark ? Colors.white54 : Colors.black38,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Top Bar ──────────────────────────────────────────────────────────────

  Widget _buildTopBar(
    BuildContext context,
    String surahName,
    QariInfo qari,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Minimize Button
          GestureDetector(
            onTap: () {
              if (AppSettings().hapticEnabled) AppHaptics.light();
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: surfaceColor,
                shape: BoxShape.circle,
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                size: 22,
                color: textColor,
              ),
            ),
          ),

          // Title
          Column(
            children: [
              Text(
                'MEMUTAR DARI MUROTTAL',
                style: TextStyle(
                  color: sageColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                surahName.isNotEmpty ? surahName : 'Murottal Al-Qur\'an',
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),

          // Symmetric spacer to keep center title perfectly centered
          const SizedBox(width: 42),
        ],
      ),
    );
  }

  // ─── Live Lyrics View ─────────────────────────────────────────────────────

  Widget _buildLiveLyricsView() {
    final ayahs = _audioService.activeSurahAyahs;
    final currentAyah = _audioService.currentAyahNumber;

    if (ayahs.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: sageColor),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ],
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

                final activeItemBg = isDark
                    ? sageColor.withValues(alpha: 0.20)
                    : sageColor.withValues(alpha: 0.14);
                final arabColor = isDark ? const Color(0xFFEDE8DF) : const Color(0xFF141713);
                final transColor = isDark ? Colors.white70 : const Color(0xFF2B3029);

                return GestureDetector(
                  key: key,
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (AppSettings().hapticEnabled) AppHaptics.light();
                    _audioService.jumpToAyah(ayahNum);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? activeItemBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 350),
                      opacity: isActive ? 1.0 : 0.40,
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
                if (AppSettings().hapticEnabled) AppHaptics.light();
                setState(() => _lyricsMode = 0);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.65)
                      : const Color(0xFFF2F0EB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: textColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Tutup',
                      style: TextStyle(
                        color: textColor,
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
    final isPlaying = _audioService.isPlaying;
    final isBuffering = _audioService.isBuffering;
    final loopMode = _audioService.loopMode;

    final isDownloaded = _audioService.downloadedSurahs.contains(currentSurah);
    final isDownloading = _audioService.downloadProgress.containsKey(currentSurah);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Row 1: Surah Name + Tombol Unduh Offline ──
          Row(
            children: [
              // Title & Qari (Clean without circular avatar, photo strictly in album cover)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surahName.isNotEmpty ? surahName : 'Al-Baqarah',
                      style: TextStyle(
                        color: textColor,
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
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.75)
                            : const Color(0xFF5A5F56),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Download Button (Replaces Quick Access star button, no outline)
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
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
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark
                        ? (isDownloaded
                            ? sageColor.withValues(alpha: 0.22)
                            : surfaceColor)
                        : (isDownloaded
                            ? sageColor.withValues(alpha: 0.15)
                            : surfaceColor),
                    shape: BoxShape.circle,
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: isDownloading
                      ? Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              value: _audioService.downloadProgress[_audioService.currentSurahNumber],
                              strokeWidth: 2.2,
                              color: sageColor,
                            ),
                          ),
                        )
                      : Icon(
                          isDownloaded
                              ? Icons.check_circle_rounded
                              : Icons.arrow_circle_down_outlined,
                          color: isDownloaded ? sageColor : textColor,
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
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  _showSpeedPicker();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    '${_audioService.playbackSpeed}x',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              // Previous
              IconButton(
                icon: const Icon(Icons.fast_rewind_rounded, size: 38),
                color: textColor,
                onPressed: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  _audioService.previousAyah();
                },
              ),

              // Big Center Play / Pause (Borderless with soft shadow)
              GestureDetector(
                onTap: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  _audioService.togglePlayPause();
                },
                child: Container(
                  width: 60,
                  height: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: sageColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: sageColor.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: isBuffering
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Icon(
                          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: isDark ? const Color(0xFF141713) : Colors.white,
                          size: 38,
                        ),
                ),
              ),

              // Next
              IconButton(
                icon: const Icon(Icons.fast_forward_rounded, size: 38),
                color: textColor,
                onPressed: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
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
                      : (isDark ? Colors.white60 : const Color(0xFF7A7F75)),
                ),
                onPressed: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  _audioService.toggleLoopMode();
                  _showLoopModeToast();
                },
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── Row 3 & 4: Progress Slider + Timestamps (Terisolasi dari rebuild layar penuh) ──
          RepaintBoundary(
            child: ValueListenableBuilder<Duration>(
              valueListenable: _audioService.positionNotifier,
              builder: (context, position, _) {
                final duration = _audioService.durationNotifier.value;
                final maxVal = duration.inMilliseconds.toDouble();
                final currVal = position.inMilliseconds
                    .toDouble()
                    .clamp(0.0, maxVal > 0 ? maxVal : 1.0);
                final remainingDuration =
                    duration > position ? duration - position : Duration.zero;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3.5,
                        activeTrackColor: sageColor,
                        inactiveTrackColor: isDark
                            ? Colors.white24
                            : const Color(0xFFE2E0D8),
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12),
                        thumbColor: sageColor,
                        overlayColor: sageColor.withValues(alpha: 0.15),
                      ),
                      child: Slider(
                        value: currVal,
                        max: maxVal > 0 ? maxVal : 1.0,
                        onChanged: (val) {
                          _audioService
                              .seek(Duration(milliseconds: val.toInt()));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(position),
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF63685F),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '-${_formatDuration(remainingDuration)}',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF63685F),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          // ── Row 5: Bottom Dock (Tidy, Evenly Spaced Controls) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // 1. Volume
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.volume_up_outlined, size: 24),
                    color: textColor,
                    onPressed: _showVolumeSlider,
                  ),
                ),

                // 2. Quran / Lyrics (Arabic Qaf) - Perfectly Centered with Mode Pill
                GestureDetector(
                  onTap: () {
                    if (AppSettings().hapticEnabled) AppHaptics.light();
                    setState(() {
                      _lyricsMode = (_lyricsMode + 1) % 2;
                    });
                    final toastMsg = _lyricsMode == 1
                        ? 'Mode Lirik Surah Aktif'
                        : 'Mode Foto Syekh (Fokus Audio)';
                    showTopNotification(context, toastMsg, icon: Icons.menu_book_rounded);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _lyricsMode > 0
                          ? sageColor.withValues(alpha: isDark ? 0.22 : 0.15)
                          : surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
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
                                      : textColor,
                                ),
                              ),
                            ),
                          ),

                          // Small active indicator in top-right corner
                          if (_lyricsMode > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: sageColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Audio Output / Speaker
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.podcasts_rounded, size: 24),
                    color: textColor,
                    onPressed: () {
                      if (AppSettings().hapticEnabled) AppHaptics.light();
                      showTopNotification(
                        context,
                        'Koneksi Audio: Speaker Internal Perangkat',
                        icon: Icons.speaker_rounded,
                      );
                    },
                  ),
                ),

                // 4. Pilih Qari
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Pilih Qari',
                    icon: const Icon(Icons.record_voice_over_rounded, size: 24),
                    color: textColor,
                    onPressed: _showQariPickerModal,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  // ─── Dialogs & Modals ─────────────────────────────────────────────────────

  void _showQariPickerModal() {
    if (AppSettings().hapticEnabled) AppHaptics.light();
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
                          leading: ClipOval(
                            child: Image.asset(
                              qari.avatar,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 44,
                                height: 44,
                                color: isDark ? Colors.white12 : const Color(0xFFE0DED7),
                                child: const Icon(Icons.person_rounded, size: 22),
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
                            if (AppSettings().hapticEnabled) AppHaptics.light();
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
    if (AppSettings().hapticEnabled) AppHaptics.light();
    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        double currentVol = _audioService.volume;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        currentVol == 0
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: sageColor,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Volume Audio',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        '${(currentVol * 100).round()}%',
                        style: TextStyle(
                          color: sageColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: sageColor,
                      thumbColor: sageColor,
                      inactiveTrackColor:
                          isDark ? Colors.white12 : const Color(0xFFE2E0D8),
                    ),
                    child: Slider(
                      value: currentVol.clamp(0.0, 1.0),
                      min: 0.0,
                      max: 1.0,
                      onChanged: (val) {
                        setModalState(() => currentVol = val);
                        _audioService.setVolume(val);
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



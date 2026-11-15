import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app_settings.dart';
import '../main.dart';
import '../murottal_audio_service.dart';
import '../murottal_player_view.dart';
import '../murottal_cover_service.dart';

class GlobalMiniPlayer extends StatefulWidget {
  const GlobalMiniPlayer({super.key});

  @override
  State<GlobalMiniPlayer> createState() => _GlobalMiniPlayerState();
}

class _GlobalMiniPlayerState extends State<GlobalMiniPlayer> {
  double _dragOffsetY = 0.0;

  void _openFullPlayer(BuildContext context) {
    final audioService = MurottalAudioService();
    if (audioService.isFullPlayerOpen) return; // Prevent double-open

    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();

    // Hide mini player immediately before navigation starts
    audioService.setFullPlayerOpen(true);

    // Use MyApp.navigatorKey so navigation works reliably from any global context
    final nav = MyApp.navigatorKey.currentState;
    if (nav != null) {
      nav.push(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const MurottalPlayerView(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(0.0, 1.0);
            const end = Offset.zero;
            const curve = Curves.easeOutCubic;
            final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            return SlideTransition(
              position: animation.drive(tween),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 320),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final audioService = MurottalAudioService();
    final settings = AppSettings.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([audioService, settings]),
      builder: (context, _) {
        final isDark = settings.isDarkMode;
        final sageColor = settings.sageColor;
        final textColor = settings.textColor;
        final surfaceColor = settings.surfaceColor;
        final bgColor = settings.bgColor;
        final containerBorder = settings.containerBorderColor;

        final isAudioActive = audioService.currentSurahNumber > 0;
        final isFullPlayerOpen = audioService.isFullPlayerOpen;

        if (!isAudioActive || isFullPlayerOpen) {
          return const SizedBox.shrink();
        }

        final surahName = audioService.currentSurahName;
        final qari = audioService.selectedQari;
        final isPlaying = audioService.isPlaying;
        final isBuffering = audioService.isBuffering;
        final currentAyah = audioService.currentAyahNumber;
        final totalAyahs = audioService.totalAyahs;

        // Calculate progress
        double progress = 0.0;
        if (audioService.duration.inMilliseconds > 0) {
          progress = (audioService.position.inMilliseconds / audioService.duration.inMilliseconds).clamp(0.0, 1.0);
        } else if (totalAyahs > 0) {
          progress = (currentAyah / totalAyahs).clamp(0.0, 1.0);
        }

        return Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).padding.bottom + 14,
          child: Transform.translate(
            offset: Offset(0, _dragOffsetY),
            child: GestureDetector(
              onTap: () => _openFullPlayer(context),
              onVerticalDragUpdate: (details) {
                if (details.primaryDelta != null && details.primaryDelta! > 0) {
                  setState(() {
                    _dragOffsetY = (_dragOffsetY + details.primaryDelta!).clamp(0.0, 120.0);
                  });
                }
              },
              onVerticalDragEnd: (details) {
                if (_dragOffsetY > 40 || (details.primaryVelocity != null && details.primaryVelocity! > 200)) {
                  if (AppSettings().hapticEnabled) HapticFeedback.mediumImpact();
                  audioService.stop();
                }
                setState(() {
                  _dragOffsetY = 0.0;
                });
              },
              child: Material(
                color: Colors.transparent,
                child: Container(
                  height: 68,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    gradient: LinearGradient(
                      colors: isDark
                          ? [
                              surfaceColor,
                              bgColor,
                            ]
                          : [
                              Colors.white,
                              surfaceColor,
                            ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: isDark
                          ? sageColor.withOpacity(0.4)
                          : containerBorder,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.6 : 0.08),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: sageColor.withOpacity(isDark ? 0.15 : 0.1),
                        blurRadius: 14,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(34),
                    child: Stack(
                      children: [
                        // Content Row
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 7, 12, 9),
                          child: Row(
                            children: [
                              // Left: Circular Artwork with Animated Equalizer Overlay
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  MurottalCoverWidget(
                                    surahNumber: audioService.currentSurahNumber,
                                    size: 52,
                                    borderRadius: 26,
                                    border: Border.all(
                                      color: sageColor.withOpacity(0.5),
                                      width: 1.5,
                                    ),
                                  ),
                                  if (isPlaying)
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withOpacity(0.35),
                                      ),
                                      child: Center(
                                        child: _BouncingEqualizer(color: sageColor),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 12),

                              // Middle: Surah Name + Qari / Ayat Info
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      surahName.isNotEmpty ? surahName : 'Murottal Al-Qur\'an',
                                      style: TextStyle(
                                        color: isDark ? Colors.white : textColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      totalAyahs > 0
                                          ? '${qari.name} • Ayat $currentAyah/$totalAyahs'
                                          : qari.name,
                                      style: TextStyle(
                                        color: isDark
                                            ? sageColor.withOpacity(0.95)
                                            : sageColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),

                              // Right: Play/Pause Button
                              GestureDetector(
                                onTap: () {
                                  if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                                  audioService.togglePlayPause();
                                },
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white : sageColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: isDark
                                            ? Colors.black.withOpacity(0.25)
                                            : sageColor.withOpacity(0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: isBuffering
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                isDark ? const Color(0xFF1A1C19) : Colors.white,
                                              ),
                                            ),
                                          )
                                        : Icon(
                                            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                            color: isDark ? const Color(0xFF1A1C19) : Colors.white,
                                            size: 28,
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Bottom: Straight Linear Progress Line
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(34),
                            ),
                            child: LinearProgressIndicator(
                              value: progress,
                              backgroundColor: isDark
                                  ? Colors.white.withOpacity(0.12)
                                  : const Color(0xFFE8E7E0),
                              valueColor: AlwaysStoppedAnimation<Color>(sageColor),
                              minHeight: 2.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        )
            .animate()
            .fadeIn(duration: 250.ms)
            .slideY(begin: 0.4, end: 0, curve: Curves.easeOutCubic);
      },
    );
  }
}

// ─── Animated Bouncing Equalizer Bars ─────────────────────────────────────────

class _BouncingEqualizer extends StatefulWidget {
  final Color color;
  const _BouncingEqualizer({required this.color});

  @override
  State<_BouncingEqualizer> createState() => _BouncingEqualizerState();
}

class _BouncingEqualizerState extends State<_BouncingEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _buildBar(6 + 10 * t),
            const SizedBox(width: 2.5),
            _buildBar(14 - 8 * t),
            const SizedBox(width: 2.5),
            _buildBar(8 + 8 * (1 - t)),
          ],
        );
      },
    );
  }

  Widget _buildBar(double height) {
    return Container(
      width: 3,
      height: height.clamp(3.0, 16.0),
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

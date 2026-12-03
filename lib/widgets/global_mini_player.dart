import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/haptic_service.dart';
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
  void _openFullPlayer(BuildContext context) {
    final audioService = MurottalAudioService();
    if (audioService.isFullPlayerOpen) return; // Prevent double-open

    if (AppSettings().hapticEnabled) AppHaptics.light();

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

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GestureDetector(
            onTap: () => _openFullPlayer(context),
            child: Material(
              color: Colors.transparent,
              child: Container(
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: surfaceColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      // Content Row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
                        child: Row(
                          children: [
                            // Left: Rounded Artwork (Kotak Tumpul) with Equalizer Overlay
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                MurottalCoverWidget(
                                  surahNumber: audioService.currentSurahNumber,
                                  size: 48,
                                  borderRadius: 12,
                                ),
                                if (isPlaying)
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      color: Colors.black.withValues(alpha: 0.35),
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
                                          ? sageColor.withValues(alpha: 0.95)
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
                                if (AppSettings().hapticEnabled) AppHaptics.light();
                                audioService.togglePlayPause();
                              },
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: sageColor,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: sageColor.withValues(alpha: 0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: isBuffering
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        )
                                      : Icon(
                                          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                ),
                              ),
                            ),

                            // Stop / Close Button
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                if (AppSettings().hapticEnabled) AppHaptics.light();
                                audioService.stop();
                              },
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.10)
                                      : Colors.black.withValues(alpha: 0.06),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: isDark ? Colors.white70 : textColor.withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bottom: Straight Linear Progress Line (Terisolasi via ValueListenableBuilder)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(16),
                          ),
                          child: ValueListenableBuilder<Duration>(
                            valueListenable: audioService.positionNotifier,
                            builder: (context, pos, _) {
                              final dur = audioService.durationNotifier.value;
                              double progress = 0.0;
                              if (dur.inMilliseconds > 0) {
                                progress = (pos.inMilliseconds /
                                        dur.inMilliseconds)
                                    .clamp(0.0, 1.0);
                              } else if (totalAyahs > 0) {
                                progress = (currentAyah / totalAyahs)
                                    .clamp(0.0, 1.0);
                              }
                              return LinearProgressIndicator(
                                value: progress,
                                backgroundColor: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : const Color(0xFFE8E7E0),
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(sageColor),
                                minHeight: 2.5,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        )
            .animate()
            .fadeIn(duration: 250.ms)
            .slideY(begin: -0.1, end: 0, curve: Curves.easeOutCubic);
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

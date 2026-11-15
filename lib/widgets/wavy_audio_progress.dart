import 'dart:math' as math;
import 'package:flutter/material.dart';

class WavyAudioProgress extends StatefulWidget {
  final double progress; // 0.0 to 1.0
  final bool isPlaying;
  final Color activeColor;
  final Color inactiveColor;
  final double height;
  final double waveAmplitude;
  final double waveFrequency;
  final double strokeWidth;

  const WavyAudioProgress({
    super.key,
    required this.progress,
    this.isPlaying = true,
    this.activeColor = const Color(0xFFB2C8BA),
    this.inactiveColor = const Color(0x33FFFFFF),
    this.height = 10,
    this.waveAmplitude = 2.5,
    this.waveFrequency = 0.06,
    this.strokeWidth = 2.5,
  });

  @override
  State<WavyAudioProgress> createState() => _WavyAudioProgressState();
}

class _WavyAudioProgressState extends State<WavyAudioProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isPlaying) {
      _animCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant WavyAudioProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_animCtrl.isAnimating) {
      _animCtrl.repeat();
    } else if (!widget.isPlaying && _animCtrl.isAnimating) {
      _animCtrl.stop();
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animCtrl,
      builder: (context, child) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _WavyLinePainter(
            progress: widget.progress.clamp(0.0, 1.0),
            phase: _animCtrl.value * 2 * math.pi,
            activeColor: widget.activeColor,
            inactiveColor: widget.inactiveColor,
            waveAmplitude: widget.isPlaying ? widget.waveAmplitude : 1.0,
            waveFrequency: widget.waveFrequency,
            strokeWidth: widget.strokeWidth,
          ),
        );
      },
    );
  }
}

class _WavyLinePainter extends CustomPainter {
  final double progress;
  final double phase;
  final Color activeColor;
  final Color inactiveColor;
  final double waveAmplitude;
  final double waveFrequency;
  final double strokeWidth;

  _WavyLinePainter({
    required this.progress,
    required this.phase,
    required this.activeColor,
    required this.inactiveColor,
    required this.waveAmplitude,
    required this.waveFrequency,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final totalWidth = size.width;
    final playedWidth = (totalWidth * progress).clamp(0.0, totalWidth);

    // 1. Draw Inactive Track (Straight subtle line)
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (playedWidth < totalWidth) {
      canvas.drawLine(
        Offset(playedWidth, centerY),
        Offset(totalWidth, centerY),
        inactivePaint,
      );
    }

    // 2. Draw Active Track (Wavy / Squiggly line)
    if (playedWidth > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final path = Path();
      path.moveTo(0, centerY);

      const step = 2.0;
      for (double x = 0; x <= playedWidth; x += step) {
        final y = centerY + waveAmplitude * math.sin(x * waveFrequency + phase);
        path.lineTo(x, y);
      }

      canvas.drawPath(path, activePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavyLinePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.phase != phase ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.waveAmplitude != waveAmplitude;
  }
}

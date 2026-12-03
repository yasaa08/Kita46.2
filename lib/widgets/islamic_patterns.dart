import 'dart:math';
import 'package:flutter/material.dart';

/// 8-Point Rub El Hizb Islamic Star Painter for Al-Qur'an
class RubElHizbPainter extends CustomPainter {
  final Color color;
  const RubElHizbPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final r = min(size.width, size.height) * 0.36;

    canvas.drawCircle(Offset(cx, cy), r, paint);
    canvas.drawCircle(Offset(cx, cy), r * 0.70, paint);
    canvas.drawCircle(Offset(cx, cy), r * 0.28, paint);

    final path1 = Path();
    final half1 = r * 0.68;
    path1.addRect(Rect.fromCenter(center: Offset(cx, cy), width: half1 * 2, height: half1 * 2));
    canvas.drawPath(path1, paint);

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(pi / 4);
    canvas.translate(-cx, -cy);
    final path2 = Path();
    path2.addRect(Rect.fromCenter(center: Offset(cx, cy), width: half1 * 2, height: half1 * 2));
    canvas.drawPath(path2, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Concentric circle ripples for PR 13
class ConcentricCirclesPainter extends CustomPainter {
  final Color color;
  const ConcentricCirclesPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final baseR = min(size.width, size.height) * 0.36;

    canvas.drawCircle(Offset(cx, cy), baseR * 0.32, paint);
    canvas.drawCircle(Offset(cx, cy), baseR * 0.65, paint);
    canvas.drawCircle(Offset(cx, cy), baseR * 0.98, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 8-Petal Rosette Flower for Himpunan Doa
class RosettePainter extends CustomPainter {
  final Color color;
  const RosettePainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final r = min(size.width, size.height) * 0.34;
    final petalR = r * 0.48;

    canvas.drawCircle(Offset(cx, cy), r * 0.22, paint);

    for (int i = 0; i < 8; i++) {
      final angle = i * (pi / 4);
      final px = cx + cos(angle) * petalR;
      final py = cy + sin(angle) * petalR;
      canvas.drawCircle(Offset(px, py), petalR, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 12-Ray Sacred Mandala Star for Asmaul Husna
class MandalaStarPainter extends CustomPainter {
  final Color color;
  const MandalaStarPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final r = min(size.width, size.height) * 0.36;

    canvas.drawCircle(Offset(cx, cy), r * 0.25, paint);
    canvas.drawCircle(Offset(cx, cy), r * 0.65, paint);
    canvas.drawCircle(Offset(cx, cy), r * 1.00, paint);

    for (int i = 0; i < 12; i++) {
      final angle = i * (pi / 6);
      final x1 = cx + cos(angle) * (r * 0.25);
      final y1 = cy + sin(angle) * (r * 0.25);
      final x2 = cx + cos(angle) * (r * 1.00);
      final y2 = cy + sin(angle) * (r * 1.00);
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Architectural Islamic Arches & Mihrab for Sholat Sunnah
class DomeArchesPainter extends CustomPainter {
  final Color color;
  const DomeArchesPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final bottomY = size.height * 0.74;
    final maxH = size.height * 0.48;

    for (int i = 1; i <= 3; i++) {
      final w = (size.height * 0.20) * i;
      final h = (maxH / 3) * i;
      final topY = bottomY - h;

      final path = Path();
      path.moveTo(cx - w, bottomY);
      path.lineTo(cx - w, bottomY - h * 0.45);
      path.cubicTo(
        cx - w * 0.8, topY + h * 0.2,
        cx - w * 0.2, topY + h * 0.05,
        cx, topY,
      );
      path.cubicTo(
        cx + w * 0.2, topY + h * 0.05,
        cx + w * 0.8, topY + h * 0.2,
        cx + w, bottomY - h * 0.45,
      );
      path.lineTo(cx + w, bottomY);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Acoustic Resonance Harmonic Rings for Murottal
class AcousticRingsPainter extends CustomPainter {
  final Color color;
  const AcousticRingsPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final r = min(size.width, size.height) * 0.36;

    canvas.drawCircle(Offset(cx, cy), r * 0.35, paint);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 1.4, height: r * 0.85),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 0.85, height: r * 1.4),
      paint,
    );
    canvas.drawCircle(Offset(cx, cy), r * 1.00, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

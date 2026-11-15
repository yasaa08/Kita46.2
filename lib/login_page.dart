import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'main.dart';
import 'app_settings.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isLoadingGoogle = false;
  bool _isLoadingGuest = false;

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoadingGoogle = true);
    try {
      if (AppSettings().hapticEnabled) HapticFeedback.mediumImpact();

      // google_sign_in v7.x: Singleton + initialize with serverClientId
      // serverClientId = Web client ID from google-services.json (client_type: 3)
      await GoogleSignIn.instance.initialize(
        serverClientId:
            '343296288430-k8avc2kauot2ms4umf7vplqc5mf1j8sj.apps.googleusercontent.com',
      );

      GoogleSignInAccount? googleUser;

      if (GoogleSignIn.instance.supportsAuthenticate()) {
        googleUser = await GoogleSignIn.instance.authenticate();
      } else {
        throw Exception('Platform tidak mendukung Google Sign-In');
      }

      // ignore: unnecessary_null_comparison
      if (googleUser == null) {
        // User membatalkan login
        if (mounted) setState(() => _isLoadingGoogle = false);
        return;
      }

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          _buildPageRoute(const HomePage()),
        );
      }
    } catch (e) {
      if (mounted) {
        String errMsg = "Gagal masuk: $e";

        // Cek jika error adalah karena SHA-1 belum didaftarkan di Firebase
        if (e.toString().contains('[16]')) {
          errMsg =
              "Error [16]: SHA-1 Debug Key belum ditambahkan di Firebase Console. Buka Terminal -> jalankan 'cd android && gradlew signingReport' lalu copy SHA-1 ke setelan Firebase.";
        } else if (e.toString().contains('canceled') ||
            e.toString().contains('cancelled')) {
          errMsg = "Login dibatalkan";
        }

        showTopNotification(context, errMsg, bgColor: Colors.redAccent);
      }
    } finally {
      if (mounted) setState(() => _isLoadingGoogle = false);
    }
  }

  Future<void> _signInAnonymously() async {
    setState(() => _isLoadingGuest = true);
    try {
      if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
      await FirebaseAuth.instance.signInAnonymously();
      if (mounted) {
        Navigator.pushReplacement(context, _buildPageRoute(const HomePage()));
      }
    } catch (e) {
      if (mounted) {
        showTopNotification(context, "Error: $e",
            bgColor: Colors.redAccent);
      }
    } finally {
      if (mounted) setState(() => _isLoadingGuest = false);
    }
  }

  PageRoute _buildPageRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (_, animation, __) => page,
      transitionDuration: const Duration(milliseconds: 400),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: animation,
        child: child,
      ),
    );
  }

  Widget _buildStarOrnament({
    required double size,
    required double rotation,
    double opacity = 0.7,
    double glowRadius = 16,
  }) {
    const sageColor = Color(0xFFB2C8BA);

    return Transform.rotate(
      angle: rotation * math.pi / 180,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          size: Size(size, size),
          painter: RoundedStarPainter(
            color: sageColor.withValues(alpha: opacity),
            shadowColor: sageColor.withValues(alpha: 0.45 * opacity),
            shadowBlur: glowRadius,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final sageGreen = settings.sageColor;
    final bgColor = settings.bgColor;
    final surfaceColor = settings.surfaceColor;
    final textColor = settings.textColor;
    final isDark = settings.isDarkMode;
    final onSage = isDark ? const Color(0xFF1A1C19) : Colors.white;
    final starOpacity = isDark ? 0.55 : 0.22;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Background decorative stars (Pojok Kanan Atas, Pojok Kiri Atas, Pojok Kiri Bawah)
          // Top-Right Corner (Rotasi & potongan unik)
          Positioned(
            top: -125,
            right: -85,
            child: _buildStarOrnament(
              size: 315,
              rotation: 48,
              opacity: starOpacity,
              glowRadius: isDark ? 36 : 18,
            )
                .animate()
                .fadeIn(delay: 200.ms, duration: 800.ms)
                .scale(
                    begin: const Offset(0.75, 0.75),
                    duration: 800.ms,
                    curve: Curves.easeOutBack),
          ),

          // Top-Left Corner (Rotasi berbeda & potongan asimetris)
          Positioned(
            top: -80,
            left: -120,
            child: _buildStarOrnament(
              size: 275,
              rotation: 105,
              opacity: starOpacity * 0.9,
              glowRadius: isDark ? 32 : 16,
            )
                .animate()
                .fadeIn(delay: 300.ms, duration: 800.ms)
                .scale(
                    begin: const Offset(0.75, 0.75),
                    duration: 800.ms,
                    curve: Curves.easeOutBack),
          ),

          // Bottom-Left Corner (Rotasi unik di sudut bawah)
          Positioned(
            bottom: -115,
            left: -90,
            child: _buildStarOrnament(
              size: 295,
              rotation: -42,
              opacity: starOpacity,
              glowRadius: isDark ? 36 : 18,
            )
                .animate()
                .fadeIn(delay: 450.ms, duration: 800.ms)
                .scale(
                    begin: const Offset(0.75, 0.75),
                    duration: 800.ms,
                    curve: Curves.easeOutBack),
          ),

          // Main Foreground Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // Logo
                  Container(
                    width: 108,
                    height: 108,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: sageGreen.withValues(alpha: 0.18),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: sageGreen.withValues(alpha: 0.08),
                          blurRadius: 20,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Image.asset('assets/images/kita462logo.png', height: 60),
                    ),
                  ).animate().fadeIn(duration: 600.ms, delay: 200.ms).scale(
                      begin: const Offset(0.8, 0.8),
                      duration: 600.ms,
                      curve: Curves.easeOutBack),

                  const SizedBox(height: 36),

                  Text(
                    "Kita 46.2",
                    style: TextStyle(
                      color: sageGreen,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 400.ms, duration: 500.ms)
                      .slideY(begin: 0.2),

                  const SizedBox(height: 12),

                  Text(
                    "Teman ibadah harianmu.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.5),
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ).animate().fadeIn(delay: 600.ms, duration: 500.ms),

                  const Spacer(flex: 3),

                  // Google Sign In Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoadingGoogle ? null : _signInWithGoogle,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: sageGreen,
                        foregroundColor: onSage,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: _isLoadingGoogle
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: onSage,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GoogleLogoWidget(size: 22),
                                SizedBox(width: 12),
                                Text(
                                  "Masuk dengan Google",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 800.ms, duration: 500.ms)
                      .slideY(begin: 0.3),

                  const SizedBox(height: 14),

                  // Guest Button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      onPressed: _isLoadingGuest ? null : _signInAnonymously,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: surfaceColor.withValues(alpha: isDark ? 0.5 : 0.8),
                        foregroundColor: sageGreen,
                        side: BorderSide(
                          color: sageGreen.withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: _isLoadingGuest
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: sageGreen,
                              ),
                            )
                          : Text(
                              "Masuk sebagai Tamu",
                              style: TextStyle(
                                color: textColor.withValues(alpha: 0.85),
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 950.ms, duration: 500.ms)
                      .slideY(begin: 0.3),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom painter for the chubby rounded 5-pointed star
class RoundedStarPainter extends CustomPainter {
  final Color color;
  final Color? shadowColor;
  final double shadowBlur;

  const RoundedStarPainter({
    required this.color,
    this.shadowColor,
    this.shadowBlur = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final outerR = size.width * 0.48;
    final innerR = size.width * 0.26;

    final pts = <Offset>[];
    for (int i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i % 2 == 0 ? outerR : innerR;
      pts.add(Offset(cx + r * math.cos(angle), cy + r * math.sin(angle)));
    }

    final path = Path();
    const tTip = 0.38;
    const tValley = 0.35;

    for (int i = 0; i < 10; i++) {
      final prev = pts[(i - 1 + 10) % 10];
      final curr = pts[i];
      final next = pts[(i + 1) % 10];

      final t = (i % 2 == 0) ? tTip : tValley;
      final pIn = Offset(
        curr.dx + (prev.dx - curr.dx) * t,
        curr.dy + (prev.dy - curr.dy) * t,
      );
      final pOut = Offset(
        curr.dx + (next.dx - curr.dx) * t,
        curr.dy + (next.dy - curr.dy) * t,
      );

      if (i == 0) {
        path.moveTo(pIn.dx, pIn.dy);
      } else {
        path.lineTo(pIn.dx, pIn.dy);
      }
      path.quadraticBezierTo(curr.dx, curr.dy, pOut.dx, pOut.dy);
    }
    path.close();

    // Draw shadow / glow if requested
    if (shadowColor != null && shadowBlur > 0) {
      final shadowPaint = Paint()
        ..color = shadowColor!
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur);
      canvas.drawPath(path, shadowPaint);
    }

    // Draw star shape
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant RoundedStarPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.shadowBlur != shadowBlur;
}

/// Official Google 4-color "G" Logo vector widget
class GoogleLogoWidget extends StatelessWidget {
  final double size;
  const GoogleLogoWidget({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: GoogleLogoPainter(),
      ),
    );
  }
}

class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()..style = PaintingStyle.fill;

    // Blue
    paint.color = const Color(0xFF4285F4);
    final bluePath = Path()
      ..moveTo(23.745, 12.27)
      ..cubicTo(23.745, 11.48, 23.67, 10.73, 23.55, 10.0)
      ..lineTo(12.0, 10.0)
      ..lineTo(12.0, 14.73)
      ..lineTo(18.58, 14.73)
      ..cubicTo(18.3, 16.24, 17.45, 17.52, 16.17, 18.38)
      ..lineTo(16.17, 21.43)
      ..lineTo(20.06, 21.43)
      ..cubicTo(22.34, 19.33, 23.745, 16.24, 23.745, 12.27)
      ..close();
    canvas.drawPath(bluePath, paint);

    // Green
    paint.color = const Color(0xFF34A853);
    final greenPath = Path()
      ..moveTo(12.0, 24.0)
      ..cubicTo(15.24, 24.0, 17.96, 22.92, 19.95, 21.08)
      ..lineTo(16.06, 18.03)
      ..cubicTo(14.98, 18.76, 13.6, 19.19, 12.0, 19.19)
      ..cubicTo(8.89, 19.19, 6.26, 17.09, 5.32, 14.25)
      ..lineTo(1.29, 14.25)
      ..lineTo(1.29, 17.37)
      ..cubicTo(3.27, 21.3, 7.33, 24.0, 12.0, 24.0)
      ..close();
    canvas.drawPath(greenPath, paint);

    // Yellow
    paint.color = const Color(0xFFFBBC05);
    final yellowPath = Path()
      ..moveTo(5.32, 14.25)
      ..cubicTo(5.08, 13.52, 4.94, 12.74, 4.94, 12.0)
      ..cubicTo(4.94, 11.26, 5.08, 10.48, 5.32, 9.75)
      ..lineTo(5.32, 6.63)
      ..lineTo(1.29, 6.63)
      ..cubicTo(0.47, 8.26, 0.0, 10.08, 0.0, 12.0)
      ..cubicTo(0.0, 13.92, 0.47, 15.74, 1.29, 17.37)
      ..lineTo(5.32, 14.25)
      ..close();
    canvas.drawPath(yellowPath, paint);

    // Red
    paint.color = const Color(0xFFEA4335);
    final redPath = Path()
      ..moveTo(12.0, 4.81)
      ..cubicTo(13.76, 4.81, 15.34, 5.42, 16.59, 6.61)
      ..lineTo(20.03, 3.17)
      ..cubicTo(17.95, 1.23, 15.23, 0.0, 12.0, 0.0)
      ..cubicTo(7.33, 0.0, 3.27, 2.7, 1.29, 6.63)
      ..lineTo(5.32, 9.75)
      ..cubicTo(6.26, 6.91, 8.89, 4.81, 12.0, 4.81)
      ..close();
    canvas.drawPath(redPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


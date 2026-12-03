import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';
import 'login_page.dart';
import 'onboarding_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _hasNavigated = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Transisi cepat (900ms) non-blocking menuju Beranda / Login
    _timer = Timer(const Duration(milliseconds: 900), () {
      _navigateToNextScreen();
    });
  }

  Future<void> _navigateToNextScreen() async {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _timer?.cancel();

    final prefs = await SharedPreferences.getInstance();
    final hasSeenOnboarding =
        prefs.getBool(OnboardingPage.hasSeenOnboardingKey) ?? false;

    if (!mounted) return;

    final Widget targetPage;
    if (!hasSeenOnboarding) {
      targetPage = const OnboardingPage();
    } else {
      final currentUser = FirebaseAuth.instance.currentUser;
      targetPage = currentUser != null ? const HomePage() : const LoginPage();
    }

    Navigator.of(context).pushReplacement(
      buildFadeRoute(targetPage),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF1A1C19)
        : theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: bgColor,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _navigateToNextScreen,
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/kita462logo.png',
                    width: 116,
                    height: 116,
                    fit: BoxFit.contain,
                  )
                      .animate()
                      .scale(
                        begin: const Offset(0.94, 0.94),
                        end: const Offset(1.0, 1.0),
                        duration: 360.ms,
                        curve: Curves.easeOutCubic,
                      )
                      .fadeIn(duration: 320.ms),
                  const SizedBox(height: 16),
                  Text(
                    'Saka',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 80.ms, duration: 320.ms),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

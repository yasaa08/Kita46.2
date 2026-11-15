import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'quick_access_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'firebase_options.dart';
import 'database_service.dart';
import 'login_page.dart';
import 'widget_service.dart';
import 'settings_page.dart';
import 'splash_screen.dart';
import 'app_settings.dart';
import 'streak_service.dart';
import 'theme/app_typography.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

// Import Halaman Menu
import 'daftar_surah_page.dart';
import 'asmaul_husna_page.dart';
import 'pr13_page.dart';
import 'sholat_sunnah_page.dart';
import 'kumpulan_doa_page.dart';
import 'murottal_page.dart';
import 'prayer_time_service.dart';
import 'prayer_notification_service.dart';
import 'widgets/global_mini_player.dart';
import 'widgets/top_notification.dart';
export 'widgets/top_notification.dart';

// Import Halaman Detail
import 'detail_surah_page.dart';
import 'detail_sholat_page.dart';
import 'detail_doa_page.dart';
import 'pr13_detail_page.dart';
import 'search_page.dart';
import 'utils/search_helper.dart';
import 'package:just_audio_background/just_audio_background.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await AppSettings().loadSettings();
  await PrayerNotificationService().init();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.kita462.quran.audio',
      androidNotificationChannelName: 'Murottal Al-Qur\'an',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      androidNotificationIcon: 'mipmap/launcher_icon',
    );
  } catch (e) {
    debugPrint('[JustAudioBackground] init error: $e');
  }
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppSettings _settings = AppSettings();

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: MyApp.navigatorKey,
      title: 'Kita 46.2',
      themeMode: _settings.themeMode,
      // ── Dark Theme (Dynamic Seed Color + Android 16 M3 Expressive Typography) ──
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _settings.seedColor,
          brightness: Brightness.dark,
          surface: _settings.surfaceColor,
          onSurface: const Color(0xFFE2E3DD),
        ),
        scaffoldBackgroundColor: _settings.bgColor,
        textTheme: AppTypography.createTextTheme(const Color(0xFFE2E3DD)),
        appBarTheme: AppBarTheme(
          backgroundColor: _settings.bgColor,
          foregroundColor: const Color(0xFFE2E3DD),
          elevation: 0,
          titleTextStyle: AppTypography.title(
            size: 20,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: const Color(0xFFE2E3DD),
          ),
        ),
      ),
      // ── Light Theme (Dynamic Seed Color + Android 16 M3 Expressive Typography) ──
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _settings.seedColor,
          brightness: Brightness.light,
          surface: _settings.surfaceColor,
          onSurface: const Color(0xFF1A1C19),
        ),
        scaffoldBackgroundColor: _settings.bgColor,
        textTheme: AppTypography.createTextTheme(const Color(0xFF1A1C19)),
        appBarTheme: AppBarTheme(
          backgroundColor: _settings.bgColor,
          foregroundColor: const Color(0xFF1A1C19),
          elevation: 0,
          titleTextStyle: AppTypography.title(
            size: 20,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: const Color(0xFF1A1C19),
          ),
        ),
        cardTheme: CardThemeData(
          color: _settings.surfaceColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _settings.containerBorderColor, width: 1),
          ),
        ),
      ),
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginPage(),
      },
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            const GlobalMiniPlayer(),
          ],
        );
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

// ─── Page Route Helper ───────────────────────────────────────────────────────
PageRoute buildSlideRoute(Widget page, {Offset begin = const Offset(1.0, 0.0)}) {
  return PageRouteBuilder(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (_, animation, __, child) {
      return SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      );
    },
  );
}

// ─── Menu Custom Painters (Watermark Line Art) ───────────────────────────────

/// Sacred 8-Pointed Star (Rub el Hizb) watermark for Al-Qur'an
class _RubElHizbPainter extends CustomPainter {
  final Color color;
  const _RubElHizbPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.44;
    final r = size.height * 0.38;

    canvas.drawCircle(Offset(cx, cy), r, paint);
    canvas.drawCircle(Offset(cx, cy), r * 0.72, paint);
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

/// Concentric circle ripples (exact match to Card 1 in reference photo) for PR 13
class _ConcentricCirclesPainter extends CustomPainter {
  final Color color;
  const _ConcentricCirclesPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.44;
    final baseR = size.height * 0.40;

    canvas.drawCircle(Offset(cx, cy), baseR * 0.30, paint);
    canvas.drawCircle(Offset(cx, cy), baseR * 0.60, paint);
    canvas.drawCircle(Offset(cx, cy), baseR * 0.90, paint);
    canvas.drawCircle(Offset(cx, cy), baseR * 1.20, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 8-Petal Rosette Flower (exact match to Card 2 in reference photo) for Doa Harian
class _RosettePainter extends CustomPainter {
  final Color color;
  const _RosettePainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.44;
    final r = size.height * 0.38;
    final petalR = r * 0.55;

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
class _MandalaStarPainter extends CustomPainter {
  final Color color;
  const _MandalaStarPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.44;
    final r = size.height * 0.38;

    canvas.drawCircle(Offset(cx, cy), r * 0.25, paint);
    canvas.drawCircle(Offset(cx, cy), r * 0.65, paint);
    canvas.drawCircle(Offset(cx, cy), r * 1.05, paint);

    for (int i = 0; i < 12; i++) {
      final angle = i * (pi / 6);
      final x1 = cx + cos(angle) * (r * 0.25);
      final y1 = cy + sin(angle) * (r * 0.25);
      final x2 = cx + cos(angle) * (r * 1.05);
      final y2 = cy + sin(angle) * (r * 1.05);
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Architectural Islamic Arches & Mihrab for Sholat Sunnah
class _DomeArchesPainter extends CustomPainter {
  final Color color;
  const _DomeArchesPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final bottomY = size.height * 0.78;
    final maxH = size.height * 0.60;

    for (int i = 1; i <= 4; i++) {
      final w = (size.height * 0.22) * i;
      final h = (maxH / 4) * i;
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
class _AcousticRingsPainter extends CustomPainter {
  final Color color;
  const _AcousticRingsPainter({this.color = const Color(0x38FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..isAntiAlias = true;

    final cx = size.width * 0.50;
    final cy = size.height * 0.44;
    final r = size.height * 0.38;

    canvas.drawCircle(Offset(cx, cy), r * 0.35, paint);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 1.5, height: r * 0.9),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 0.9, height: r * 1.5),
      paint,
    );
    canvas.drawCircle(Offset(cx, cy), r * 1.05, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MenuCardModel {
  final String title;
  final IconData icon;
  final Widget page;
  final Color startColor;
  final Color endColor;
  final Color glowColor;
  final CustomPainter painter;

  const _MenuCardModel({
    required this.title,
    required this.icon,
    required this.page,
    required this.startColor,
    required this.endColor,
    required this.glowColor,
    required this.painter,
  });
}

class _ThreePrayers {
  final String prevName;
  final String prevTime;
  final String currName;
  final String currTime;
  final String nextName;
  final String nextTime;

  const _ThreePrayers({
    required this.prevName,
    required this.prevTime,
    required this.currName,
    required this.currTime,
    required this.nextName,
    required this.nextTime,
  });
}

// ─── HomePage ─────────────────────────────────────────────────────────────────
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  final List<Map<String, dynamic>> _searchData = [];
  late AnimationController _settingsController;
  final AppSettings _settings = AppSettings();
  final QuickAccessService _quickAccess = QuickAccessService();
  final PrayerTimeService _prayerService = PrayerTimeService();
  final PrayerNotificationService _prayerNotifService = PrayerNotificationService();
  StreamSubscription<Uri?>? _widgetClickSub;
  Timer? _countdownTimer;
  bool _isMenuSlideMode = false;

  void _loadMenuViewPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _isMenuSlideMode = prefs.getBool('menu_slide_mode') ?? false;
        });
      }
    } catch (_) {}
  }

  void _saveMenuViewPreference(bool isSlide) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('menu_slide_mode', isSlide);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _loadMenuViewPreference();
    _loadAllSearchData();
    WidgetService.refreshFromFirestore();
    _settings.addListener(_onSettingsChange);
    _quickAccess.addListener(_onQuickAccessChange);
    _quickAccess.loadItems();
    _prayerService.addListener(_onPrayerChange);
    _prayerService.init();
    _prayerNotifService.addListener(_onPrayerNotifChange);
    _prayerNotifService.loadSettings();
    StreakService().loadStreak();
    _settingsController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    // Widget click navigation — cold start
    _checkWidgetLaunch();

    // Widget click navigation — warm start (app already running)
    _widgetClickSub = WidgetService.widgetClicked.listen(_handleWidgetClick);

    // Prayer countdown refresh every second
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _settingsController.dispose();
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onQuickAccessChange);
    _prayerService.removeListener(_onPrayerChange);
    _prayerNotifService.removeListener(_onPrayerNotifChange);
    _widgetClickSub?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});
  void _onQuickAccessChange() => setState(() {});
  void _onPrayerChange() => setState(() {});
  void _onPrayerNotifChange() => setState(() {});

  // ─── Widget Click Navigation ──────────────────────────────────────────────

  Future<void> _checkWidgetLaunch() async {
    final uri = await WidgetService.getWidgetClickUri();
    if (uri != null && mounted) {
      // Small delay to ensure the page is fully built before navigating
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _handleWidgetClick(uri);
      });
    }
  }

  void _handleWidgetClick(Uri? uri) {
    if (uri == null || !mounted) return;

    final host = uri.host; // 'quran' or 'pr13'

    if (host == 'quran') {
      _navigateToQuranFromWidget();
    } else if (host == 'pr13') {
      Navigator.push(context, buildSlideRoute(const Pr13Page()));
    }
  }

  Future<void> _navigateToQuranFromWidget() async {
    final surahData = await WidgetService.getLastReadSurah();
    if (!mounted) return;

    if (surahData != null && surahData['number'] != null && surahData['number'] > 0) {
      Navigator.push(
        context,
        buildSlideRoute(DetailSurahPage(
          surahNumber: surahData['number'],
          surahName: surahData['name'] ?? '',
          revelation: '',
        )),
      );
    } else {
      // No reading history — open surah list
      Navigator.push(context, buildSlideRoute(const DaftarSurahPage()));
    }
  }

  Widget _getGreeting(Color color) {
    var hour = DateTime.now().hour;
    String text;
    IconData icon;
    
    if (hour >= 5 && hour < 11) {
      text = 'Selamat Pagi';
      icon = Icons.wb_twilight_rounded;
    } else if (hour >= 11 && hour < 15) {
      text = 'Selamat Siang';
      icon = Icons.wb_sunny_rounded;
    } else if (hour >= 15 && hour < 18) {
      text = 'Selamat Sore';
      icon = Icons.wb_cloudy_rounded;
    } else {
      text = 'Selamat Malam';
      icon = Icons.nights_stay_rounded;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: TextStyle(color: color, fontSize: 15)),
        const SizedBox(width: 6),
        Icon(icon, color: color, size: 16),
      ],
    );
  }

  String _getSubGreeting() {
    var hour = DateTime.now().hour;
    if (hour >= 5 && hour < 11) return 'Jangan Lupa Sholat Dhuha ya!';
    if (hour >= 11 && hour < 15) return 'Waktunya istirahat, yuk baca doa!';
    if (hour >= 15 && hour < 18) return 'Jangan lupa Doa Pagi Sore ya!';
    return 'Jangan lupa baca Ayat Kursi sebelum tidur!';
  }

  Future<void> _loadAllSearchData() async {
    _searchData.clear();
    _searchData.addAll([
      {
        'title': "Baca Qur'an",
        'type': 'Menu',
        'icon': Icons.book,
        'page': const DaftarSurahPage()
      },
      {
        'title': "PR 13",
        'type': 'Menu',
        'icon': Icons.spa_rounded,
        'page': const Pr13Page()
      },
      {
        'title': "Asmaul Husna",
        'type': 'Menu',
        'icon': Icons.tag_rounded,
        'page': const AsmaulHusnaPage()
      },
      {
        'title': "Sholat Sunnah",
        'type': 'Menu',
        'icon': Icons.mosque,
        'page': const SholatSunnahPage()
      },
      {
        'title': "Kumpulan Doa",
        'type': 'Menu',
        'icon': Icons.self_improvement_rounded,
        'page': const KumpulanDoaPage()
      },
    ]);

    Future.microtask(() async {
      try {
        final res = await rootBundle.loadString('assets/list_surah.json');
        final List list = json.decode(res);
        for (var s in list) {
          final surahName =
              (s['name'] ?? s['name_latin'] ?? 'Surah').toString();
          _searchData.add({
            'title': surahName,
            'searchKey': "surah ${s['number']} $surahName",
            'type': 'Surah',
            'icon': Icons.auto_stories,
            'data': s
          });
        }
      } catch (_) {}

      try {
        final res = await rootBundle
            .loadString('assets/Sholat sunnah/Sholatsunnah.json');
        final List list = json.decode(res);
        for (var sh in list) {
          _searchData.add({
            'title': sh['title'] ?? 'Sholat',
            'type': 'Sholat',
            'icon': Icons.wb_sunny_outlined,
            'data': sh
          });
        }
      } catch (_) {}

      try {
        final res = await rootBundle.loadString('assets/PR 13/pr13.json');
        final List list = json.decode(res);
        for (var pr in list) {
          _searchData.add({
            'title': pr['title'] ?? 'PR 13',
            'type': 'PR 13',
            'icon': Icons.spa_rounded,
            'data': pr
          });
        }
      } catch (_) {}

      try {
        final res = await rootBundle
            .loadString('assets/kumpulan doa/kumpulan_doa.json');
        final List list = json.decode(res);
        for (var d in list) {
          _searchData.add({
            'title': d['title'] ?? 'Doa',
            'type': 'Doa',
            'icon': Icons.self_improvement_rounded,
            'data': d
          });
        }
      } catch (_) {}

      if (mounted) setState(() {});
    });
  }

  Future<void> _submitFeedback(String message) async {
    if (message.trim().isEmpty) {
      showTopNotification(context, 'Tulis pesan dulu ya!', bgColor: Colors.orangeAccent);
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      showTopNotification(context, 'Kamu perlu login untuk mengirim saran', bgColor: Colors.orangeAccent);
      return;
    }
    try {
      await FirebaseFirestore.instance.collection('feedbacks').add({
        'uid': user.uid,
        'email': user.email,
        'name': user.displayName ?? 'Pengguna',
        'message': message,
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(context);
        showTopNotification(context, "Jazzakumullahu Khoiro!");
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showTopNotification(context, 'Gagal kirim: $e', bgColor: Colors.redAccent);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sageColor = _settings.sageColor;
    final bgColor = _settings.bgColor;
    final surfaceColor = _settings.surfaceColor;
    final textColor = _settings.textColor;

    final mosqueTheme = _prayerService.getCurrentMosqueTheme();
    final nextPrayer = _prayerService.getNextPrayer();

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        slivers: [
          // Dynamic Mosque Header with Carousel
          SliverToBoxAdapter(
            child: _buildHeaderCarousel(
              context: context,
              sageColor: sageColor,
              surfaceColor: surfaceColor,
              bgColor: bgColor,
              textColor: textColor,
              theme: mosqueTheme,
              nextPrayer: nextPrayer,
            ),
          ),

          // Main Body Content
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 18),

                // Adzan Onboarding Prompt Banner
                if (_prayerNotifService.showAdzanPrompt) ...[
                  _buildAdzanPromptBanner(
                    context: context,
                    sageColor: sageColor,
                    surfaceColor: surfaceColor,
                    textColor: textColor,
                  ),
                  const SizedBox(height: 18),
                ],

                // Menu Section Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Menu",
                      style: AppTypography.titleLarge(
                        color: textColor,
                        letterSpacing: -0.3,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        if (_settings.hapticEnabled) HapticFeedback.selectionClick();
                        setState(() {
                          _isMenuSlideMode = !_isMenuSlideMode;
                        });
                        _saveMenuViewPreference(_isMenuSlideMode);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isMenuSlideMode
                                  ? Icons.grid_view_rounded
                                  : Icons.view_carousel_rounded,
                              size: 14,
                              color: sageColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _isMenuSlideMode ? "Grid" : "Slide",
                              style: AppTypography.label(
                                size: 12,
                                weight: FontWeight.w600,
                                color: sageColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Bento Tile Box Menu (Opsi 3)
                _buildBentoGridMenu(context, sageColor, surfaceColor, textColor),

                const SizedBox(height: 28),

                // Quick Access Section
                _buildQuickAccessSection(sageColor, surfaceColor, textColor),

                const SizedBox(height: 120),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Header Prayer & Resume Unified Card ───────────────────────────────────

  _ThreePrayers _getThreeConsecutivePrayers(String currentNextPrayerName) {
    const prayers = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];
    final prayerTimes = _prayerService.getPrayerTimes();
    int idx = prayers.indexOf(currentNextPrayerName);
    if (idx == -1) idx = 0;

    final prevIdx = (idx - 1 + prayers.length) % prayers.length;
    final nextIdx = (idx + 1) % prayers.length;

    final prevName = prayers[prevIdx];
    final currName = prayers[idx];
    final nextName = prayers[nextIdx];

    return _ThreePrayers(
      prevName: prevName,
      prevTime: prayerTimes[prevName] ?? '--:--',
      currName: currName,
      currTime: prayerTimes[currName] ?? '--:--',
      nextName: nextName,
      nextTime: prayerTimes[nextName] ?? '--:--',
    );
  }

  Widget _buildHeaderCarousel({
    required BuildContext context,
    required Color sageColor,
    required Color surfaceColor,
    required Color bgColor,
    required Color textColor,
    required MosqueThemeData theme,
    required Map<String, String> nextPrayer,
  }) {
    final isDark = _settings.isDarkMode;
    final hijriDate = _prayerService.getHijriDateString();
    final cityName = _prayerService.selectedCity.name;
    final provinceName = _prayerService.selectedCity.province;
    final prayerName = nextPrayer['name'] ?? 'Subuh';
    final prayerTime = nextPrayer['time'] ?? '04:40';
    final threePrayers = _getThreeConsecutivePrayers(prayerName);

    const textShadows = [
      Shadow(
        color: Color(0xCC000000),
        blurRadius: 6,
        offset: Offset(0, 1),
      ),
    ];

    return SizedBox(
      height: 335,
      width: double.infinity,
      child: Stack(
        children: [
          // 1. Mosque Background Photo
          Positioned.fill(
            child: Image.asset(
              theme.assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/images/BaitulMunir.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: isDark ? const Color(0xFF1E2822) : const Color(0xFF3B5E4B),
                ),
              ),
            ),
          ),

          // 2. High-Contrast Gradient Scrim (Vibrant & Mosque Photo Friendly)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.black.withValues(alpha: 0.12),
                    Colors.black.withValues(alpha: 0.38),
                    bgColor,
                  ],
                  stops: const [0.0, 0.40, 0.82, 1.0],
                ),
              ),
            ),
          ),

          // 3. Content overlay
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const SizedBox(height: 8),

                // Top Bar: Search Bar + Settings Icon
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      // Search Bar Glassmorphism
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                            Navigator.push(
                              context,
                              buildSlideRoute(SearchPage(searchData: _searchData)),
                            );
                          },
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? surfaceColor.withValues(alpha: 0.7)
                                  : Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isDark
                                    ? sageColor.withValues(alpha: 0.25)
                                    : const Color(0xFFE2E0D8),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.search_rounded,
                                    color: sageColor, size: 20),
                                const SizedBox(width: 10),
                                Text(
                                  'Cari surah, doa...',
                                  style: AppTypography.body(
                                    size: 13.5,
                                    weight: FontWeight.w400,
                                    color: isDark
                                        ? textColor.withValues(alpha: 0.6)
                                        : const Color(0xFF555952),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Settings Button
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? surfaceColor.withValues(alpha: 0.7)
                              : Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? sageColor.withValues(alpha: 0.25)
                                : const Color(0xFFE2E0D8),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: RotationTransition(
                            turns: _settingsController,
                            child: Icon(
                              Icons.settings_outlined,
                              color: isDark
                                  ? textColor.withValues(alpha: 0.9)
                                  : const Color(0xFF222620),
                              size: 20,
                            ),
                          ),
                          onPressed: () async {
                            if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                            _settingsController.forward(from: 0.0);
                            await Future.delayed(const Duration(milliseconds: 250));
                            if (mounted) {
                              Navigator.push(
                                context,
                                buildSlideRoute(const SettingsPage()),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ─── Single Unified Prayer & Resume Card (Jadwal Salat di Kiri Tengah, Save di Kanan Bawah) ───
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        // Row 1: Tanggal Hijriyah & Lokasi Kota
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                hijriDate,
                                style: AppTypography.label(
                                  size: 12,
                                  weight: FontWeight.w500,
                                  color: Colors.white,
                                  shadows: textShadows,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                                _showCityPickerModal(sageColor, surfaceColor, textColor);
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 14,
                                    color: sageColor,
                                    shadows: textShadows,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    provinceName.isNotEmpty ? '$cityName, $provinceName' : cityName,
                                    style: AppTypography.title(
                                      size: 12.5,
                                      weight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                      color: Colors.white,
                                      shadows: textShadows,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: Colors.white,
                                    shadows: textShadows,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Main Content Area: Kiri Tetap Dipinggir Vertikal di Tengah-tengah, Kanan Lebih ke Bawah
                        Expanded(
                          child: Row(
                            children: [
                              // Kiri: Tetap di Pinggir Kiri, Vertikal di Tengah-tengah (Bukan di Atas, Bukan di Bawah)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _buildVerticalPrayerReel(
                                  threePrayers: threePrayers,
                                  sageColor: sageColor,
                                ),
                              ),

                              const Spacer(),

                              // Kanan: Tetap di Kanan, Posisi Lebih ke Bawah (Tidak Kehalang)
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: _buildRightUnifiedResumeCard(
                                    context: context,
                                    sageColor: sageColor,
                                    surfaceColor: surfaceColor,
                                    textColor: textColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Kincir Jadwal Salat Vertikal (Dipinggir Kiri, Vertikal di Tengah-tengah) ──
  Widget _buildVerticalPrayerReel({
    required _ThreePrayers threePrayers,
    required Color sageColor,
  }) {
    const textShadows = [
      Shadow(
        color: Color(0xD9000000),
        blurRadius: 6,
        offset: Offset(0, 1),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Adzan Sebelumnya (Floating Teks Jelas di Atas)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                threePrayers.prevName,
                style: AppTypography.title(
                  size: 13,
                  weight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: Colors.white.withValues(alpha: 0.75),
                  shadows: textShadows,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                threePrayers.prevTime,
                style: AppTypography.title(
                  size: 13,
                  weight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: Colors.white.withValues(alpha: 0.85),
                  shadows: textShadows,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // 2. Adzan Berikutnya / Aktif (Badge Besar & Menonjol - Hero Item)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: sageColor,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF161F18),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                threePrayers.currName.toUpperCase(),
                style: AppTypography.title(
                  size: 13,
                  weight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: const Color(0xFF161F18),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                threePrayers.currTime,
                style: AppTypography.displayMedium(
                  color: const Color(0xFF161F18),
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // 3. Adzan Setelah Selanjutnya (Floating Teks Jelas di Bawah)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                threePrayers.nextName,
                style: AppTypography.title(
                  size: 13,
                  weight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: Colors.white.withValues(alpha: 0.75),
                  shadows: textShadows,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                threePrayers.nextTime,
                style: AppTypography.title(
                  size: 13,
                  weight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: Colors.white.withValues(alpha: 0.85),
                  shadows: textShadows,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Save Al-Qur'an & Save PR 13 Menyatu (Kanan Bawah, Ramping) ─────────────
  Widget _buildRightUnifiedResumeCard({
    required BuildContext context,
    required Color sageColor,
    required Color surfaceColor,
    required Color textColor,
  }) {
    return StreamBuilder<DocumentSnapshot>(
      stream: DatabaseService().userHistory,
      builder: (context, snapshot) {
        final user = FirebaseAuth.instance.currentUser;
        final isGuest = user == null || user.isAnonymous;

        String quranTitle = "Al-Qur'an";
        String quranSubtitle = isGuest ? "Login simpan" : "Lanjut baca";
        VoidCallback onQuranTap = () {
          if (_settings.hapticEnabled) HapticFeedback.lightImpact();
          if (isGuest) {
            Navigator.push(context, buildSlideRoute(const LoginPage()));
          } else {
            Navigator.push(context, buildSlideRoute(const DaftarSurahPage()));
          }
        };

        String prTitle = "PR 13";
        String prSubtitle = isGuest ? "Mode Tamu" : "Mulai dzikir";
        VoidCallback onPrTap = () {
          if (_settings.hapticEnabled) HapticFeedback.lightImpact();
          if (isGuest) {
            Navigator.push(context, buildSlideRoute(const LoginPage()));
          } else {
            final prMatch = _searchData.firstWhere(
              (item) => item['type'] == 'PR 13',
              orElse: () => {},
            );
            if (prMatch.isNotEmpty) {
              Navigator.push(
                context,
                buildSlideRoute(Pr13DetailPage(
                  doaData: prMatch['data'],
                  initialCount: 0,
                )),
              );
            }
          }
        };

        if (!isGuest && snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          final surahDataRaw = data['last_read_surah'];
          final int lastSurahNum = surahDataRaw is Map ? (surahDataRaw['number'] ?? 0) : 0;
          final String surahName = surahDataRaw is Map ? (surahDataRaw['name'] ?? "") : "";
          final int lastAyah = surahDataRaw is Map ? (surahDataRaw['ayah'] ?? 0) : 0;

          if (lastSurahNum > 0 && surahName.isNotEmpty) {
            quranTitle = surahName;
            quranSubtitle = lastAyah > 0 ? "Ayat $lastAyah • Lanjut" : "Lanjut baca";
            onQuranTap = () {
              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
              Navigator.push(
                context,
                buildSlideRoute(DetailSurahPage(
                  surahNumber: lastSurahNum,
                  surahName: surahName,
                  revelation: '',
                )),
              );
            };
          }

          final String lastPrTitle = data['last_pr13_title'] ?? '';
          final int rawPrCount = (data['last_pr13_count'] ?? 0).toInt();
          final String? lastPrDate = data['last_pr13_date'] as String?;
          final now = DateTime.now();
          final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          final int lastCount = (lastPrDate == today) ? rawPrCount : 0;

          if (lastPrTitle.isNotEmpty && lastPrTitle != '-') {
            prTitle = lastPrTitle;
            prSubtitle = lastCount > 0 ? "$lastCount hitungan • Lanjut" : "Mulai dzikir";
            onPrTap = () {
              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
              final prMatch = _searchData.firstWhere(
                (item) => item['type'] == 'PR 13' && item['title'] == lastPrTitle,
                orElse: () => {},
              );
              if (prMatch.isNotEmpty) {
                Navigator.push(
                  context,
                  buildSlideRoute(Pr13DetailPage(
                    doaData: prMatch['data'],
                    initialCount: lastCount,
                  )),
                );
              }
            };
          }
        }

        return Container(
          width: 180,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Al-Qur'an
              InkWell(
                onTap: onQuranTap,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: sageColor.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(Icons.auto_stories_rounded, color: sageColor, size: 14),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              quranTitle,
                              style: AppTypography.title(
                                size: 12.5,
                                weight: FontWeight.w600,
                                letterSpacing: -0.2,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              quranSubtitle,
                              style: AppTypography.body(
                                size: 10.5,
                                weight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),

              // Divider Halus
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                child: Divider(
                  height: 1,
                  thickness: 0.6,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),

              // 2. PR 13
              InkWell(
                onTap: onPrTap,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: sageColor.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(Icons.spa_rounded, color: sageColor, size: 14),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              prTitle,
                              style: AppTypography.title(
                                size: 12.5,
                                weight: FontWeight.w600,
                                letterSpacing: -0.2,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              prSubtitle,
                              style: AppTypography.body(
                                size: 10.5,
                                weight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── Adzan Onboarding Prompt Banner ──────────────────────────────────────────
  Widget _buildAdzanPromptBanner({
    required BuildContext context,
    required Color sageColor,
    required Color surfaceColor,
    required Color textColor,
  }) {
    final isDark = _settings.isDarkMode;
    final primaryBtnBg = sageColor;
    final primaryBtnText = isDark ? const Color(0xFF1A1C19) : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? sageColor.withOpacity(0.18) : const Color(0xFFE2E0D8),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: sageColor.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_active_outlined,
              color: sageColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Aktifkan Adzan?",
                  style: AppTypography.title(
                    size: 14,
                    weight: FontWeight.w700,
                    letterSpacing: -0.25,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Dapatkan pengingat waktu sholat.",
                  style: AppTypography.body(
                    size: 12,
                    weight: FontWeight.w400,
                    color: textColor.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: Icon(
              Icons.close_rounded,
              color: textColor.withOpacity(0.4),
              size: 18,
            ),
            onPressed: () {
              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
              _prayerNotifService.dismissPrompt();
            },
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () async {
              if (_settings.hapticEnabled) HapticFeedback.mediumImpact();
              final granted = await _prayerNotifService.enableFromPrompt();
              if (context.mounted) {
                showTopNotification(
                  context,
                  granted
                      ? "Pengingat sholat diaktifkan"
                      : "Pengingat sholat diaktifkan (periksa izin notifikasi sistem)",
                );
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: primaryBtnBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "Aktifkan",
                style: AppTypography.label(
                  size: 12,
                  weight: FontWeight.w600,
                  color: primaryBtnText,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBentoGridMenu(
      BuildContext context, Color sage, Color surface, Color textColor) {
    final items = [
      _MenuCardModel(
        title: "Al-Qur'an",
        icon: FlutterIslamicIcons.quran2,
        page: const DaftarSurahPage(),
        startColor: const Color(0xFF1B4D36),
        endColor: const Color(0xFF0C2419),
        glowColor: const Color(0xFF2E8B57),
        painter: const _RubElHizbPainter(),
      ),
      _MenuCardModel(
        title: "PR 13",
        icon: FlutterIslamicIcons.tasbih2,
        page: const Pr13Page(),
        startColor: const Color(0xFF134E7B),
        endColor: const Color(0xFF071B2B),
        glowColor: const Color(0xFF1E88E5),
        painter: const _ConcentricCirclesPainter(),
      ),
      _MenuCardModel(
        title: "Doa Harian",
        icon: FlutterIslamicIcons.prayingPerson,
        page: const KumpulanDoaPage(),
        startColor: const Color(0xFF5A1E38),
        endColor: const Color(0xFF180710),
        glowColor: const Color(0xFFC2185B),
        painter: const _RosettePainter(),
      ),
      _MenuCardModel(
        title: "Asmaul Husna",
        icon: FlutterIslamicIcons.allah99,
        page: const AsmaulHusnaPage(),
        startColor: const Color(0xFF6B4515),
        endColor: const Color(0xFF1F1306),
        glowColor: const Color(0xFFD4882B),
        painter: const _MandalaStarPainter(),
      ),
      _MenuCardModel(
        title: "Sholat Sunnah",
        icon: FlutterIslamicIcons.sajadah,
        page: const SholatSunnahPage(),
        startColor: const Color(0xFF382563),
        endColor: const Color(0xFF120C20),
        glowColor: const Color(0xFF6A4FB8),
        painter: const _DomeArchesPainter(),
      ),
      _MenuCardModel(
        title: "Murottal",
        icon: Icons.headphones_rounded,
        page: const MurottalPage(),
        startColor: const Color(0xFF125255),
        endColor: const Color(0xFF071B1C),
        glowColor: const Color(0xFF1CA7A6),
        painter: const _AcousticRingsPainter(),
      ),
    ];

    if (_isMenuSlideMode) {
      return SizedBox(
        height: 155,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (ctx, i) {
            return SizedBox(
              width: 150,
              child: _buildNewMenuCard(
                context: ctx,
                item: items[i],
                index: i,
                height: 155,
              ),
            );
          },
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[0],
                index: 0,
                height: 124,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[1],
                index: 1,
                height: 124,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[2],
                index: 2,
                height: 124,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[3],
                index: 3,
                height: 124,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[4],
                index: 4,
                height: 124,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildNewMenuCard(
                context: context,
                item: items[5],
                index: 5,
                height: 124,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNewMenuCard({
    required BuildContext context,
    required _MenuCardModel item,
    required int index,
    required double height,
    double? width,
  }) {
    final isDark = _settings.isDarkMode;

    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        // ZERO BORDER OUTLINE (as explicitly requested: "border outline nya hapus aja")
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.3),
          radius: 1.2,
          colors: [
            item.glowColor,
            item.startColor,
            item.endColor,
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            if (_settings.hapticEnabled) HapticFeedback.lightImpact();
            Navigator.push(context, buildSlideRoute(item.page));
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                // 1. Centered geometric line-art watermark
                Positioned.fill(
                  child: CustomPaint(
                    painter: item.painter,
                  ),
                ),

                // 2. Top-Left Islamic Icon Pill
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.all(7.5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.icon,
                      color: Colors.white.withValues(alpha: 0.95),
                      size: 17,
                    ),
                  ),
                ),

                // 3. Subtle bottom gradient overlay for crystal clear typography
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 65,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.38),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Card Content: Title at bottom-left (Plus Jakarta Sans Bold, M3 Expressive, no description)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      item.title,
                      style: AppTypography.title(
                        size: 16,
                        weight: FontWeight.w700,
                        letterSpacing: -0.35,
                        color: Colors.white,
                        shadows: const [
                          Shadow(
                            color: Color(0x99000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 50 + index * 30))
        .fadeIn(duration: 280.ms)
        .scale(begin: const Offset(0.93, 0.93), curve: Curves.easeOutBack);
  }

  // ─── Modal Pilih Kota (Tanpa GPS) ──────────────────────────────────────────

  void _showCityPickerModal(Color sage, Color surface, Color textColor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = PrayerTimeService.supportedCities.where((c) {
              return c.name.toLowerCase().contains(query.toLowerCase()) ||
                  c.province.toLowerCase().contains(query.toLowerCase());
            }).toList();

            return SafeArea(
              child: Container(
                height: MediaQuery.of(context).size.height * 0.7,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  children: [
                    // Handle indicator
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: textColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header Title
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded, color: sage, size: 22),
                        const SizedBox(width: 10),
                        Text(
                          "Pilih Kota Jadwal Sholat",
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Auto Location Card (GPS HP)
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        if (_settings.hapticEnabled) HapticFeedback.selectionClick();
                        setModalState(() {});
                        final success = await _prayerService.detectDeviceLocation();
                        if (mounted) {
                          Navigator.pop(ctx);
                          if (success) {
                            showTopNotification(
                              context,
                              "Lokasi otomatis aktif: ${_prayerService.selectedCity.name}",
                              icon: Icons.my_location_rounded,
                            );
                          } else {
                            showTopNotification(
                              context,
                              "Gagal mendeteksi lokasi HP, pastikan GPS aktif",
                              icon: Icons.location_off_rounded,
                            );
                          }
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: _prayerService.isAutoLocation
                              ? sage.withOpacity(0.12)
                              : textColor.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _prayerService.isAutoLocation
                                ? sage.withOpacity(0.4)
                                : textColor.withOpacity(0.08),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: sage.withOpacity(_prayerService.isAutoLocation ? 0.22 : 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: _prayerService.isDetectingLocation
                                  ? Center(
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: sage,
                                        ),
                                      ),
                                    )
                                  : Icon(
                                      Icons.my_location_rounded,
                                      color: sage,
                                      size: 19,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        "Gunakan Lokasi HP (GPS)",
                                        style: TextStyle(
                                          color: textColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (_prayerService.isAutoLocation) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: sage,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            "AKTIF",
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _prayerService.isAutoLocation
                                        ? "Otomatis: ${_prayerService.selectedCity.name} (${_prayerService.selectedCity.province})"
                                        : "Deteksi otomatis kota & koordinat dari HP",
                                    style: TextStyle(
                                      color: textColor.withOpacity(0.55),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _prayerService.isAutoLocation
                                  ? Icons.check_circle_rounded
                                  : Icons.chevron_right_rounded,
                              color: _prayerService.isAutoLocation ? sage : textColor.withOpacity(0.35),
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Search field
                    TextField(
                      onChanged: (val) {
                        setModalState(() {
                          query = val;
                        });
                      },
                      style: TextStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "Atau pilih kota manual...",
                        hintStyle: TextStyle(
                          color: textColor.withOpacity(0.4),
                          fontSize: 13,
                        ),
                        prefixIcon:
                            Icon(Icons.search_rounded, color: sage, size: 18),
                        filled: true,
                        fillColor: Colors.black.withOpacity(0.2),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: sage.withOpacity(0.2)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: sage.withOpacity(0.2)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: sage),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // City List
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => Divider(
                          color: textColor.withOpacity(0.06),
                          height: 1,
                        ),
                        itemBuilder: (context, i) {
                          final city = filtered[i];
                          final isSelected = !_prayerService.isAutoLocation &&
                              city.name == _prayerService.selectedCity.name;

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            title: Text(
                              city.name,
                              style: TextStyle(
                                color: isSelected ? sage : textColor,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              city.province,
                              style: TextStyle(
                                color: textColor.withOpacity(0.4),
                                fontSize: 12,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(Icons.check_circle_rounded,
                                    color: sage, size: 20)
                                : null,
                            onTap: () {
                              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                              _prayerService.setCity(city);
                              Navigator.pop(ctx);
                              showTopNotification(
                                context,
                                "Kota jadwal sholat: ${city.name}",
                                icon: Icons.location_on_rounded,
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
      },
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  Widget _historySubCard(String label, String title, String sub,
      IconData icon, Color cardColor, Color textColor, Color sageColor, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
        onTap();
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: _settings.isDarkMode ? textColor.withOpacity(0.5) : const Color(0xFF5A5F56), size: 14),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _settings.isDarkMode ? textColor.withOpacity(0.6) : const Color(0xFF5A5F56))),
        ]),
        const SizedBox(height: 6),
        Text(title,
            style: TextStyle(
                color: textColor,
                fontSize: 14,
                fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(sub,
            style: TextStyle(
                color: sageColor,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }

  // ─── Quick Access Section ──────────────────────────────────────────────────

  Widget _buildQuickAccessSection(Color sage, Color surface, Color textColor) {
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = user == null || user.isAnonymous;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Quick Access",
              style: AppTypography.titleLarge(
                color: textColor,
                letterSpacing: -0.3,
              ),
            ),
            if (!isGuest && _quickAccess.items.isNotEmpty)
              GestureDetector(
                onTap: () {
                  if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                  _showEditQuickAccessSheet(sage, surface, textColor);
                },
                child: Text(
                  "Edit",
                  style: AppTypography.label(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: sage,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Content — guest, empty, or populated
        isGuest
            ? _buildQuickAccessGuestCard(sage, surface, textColor)
            : _quickAccess.isEmpty
                ? _buildQuickAccessEmptyCard(sage, surface, textColor)
                : _buildQuickAccessList(sage, surface, textColor),
      ],
    ).animate(delay: 700.ms).fadeIn(duration: 400.ms).slideY(begin: 0.05);
  }

  Widget _buildQuickAccessGuestCard(Color sage, Color surface, Color textColor) {
    final isDark = _settings.isDarkMode;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? sage.withOpacity(0.12) : const Color(0xFFE8E7E0),
          width: 1,
        ),
        boxShadow: [
          if (!isDark)
            const BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: sage.withOpacity(isDark ? 0.1 : 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.lock_outline_rounded,
              color: sage,
              size: 18,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Login untuk Quick Access",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Simpan akses cepat ke surat favoritmu",
                  style: TextStyle(
                    color: isDark ? textColor.withOpacity(0.5) : const Color(0xFF5A5F56),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAccessEmptyCard(Color sage, Color surface, Color textColor) {
    final isDark = _settings.isDarkMode;

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
        _showAddQuickAccessSheet(sage, surface, textColor);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? sage.withOpacity(0.12) : const Color(0xFFE8E7E0),
            width: 1,
          ),
          boxShadow: [
            if (!isDark)
              const BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: sage.withOpacity(isDark ? 0.1 : 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.add_rounded,
                color: sage,
                size: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Tambah Akses Cepat",
              style: TextStyle(
                color: isDark ? textColor.withOpacity(0.6) : const Color(0xFF5A5F56),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessList(Color sage, Color surface, Color textColor) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _quickAccess.items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // First card is always the "+ Tambah" button
          if (index == 0) {
            return _buildAddQuickAccessCard(sage, surface, textColor);
          }
          final item = _quickAccess.items[index - 1];
          return _buildQuickAccessItemCard(item, sage, surface, textColor)
              .animate(key: ValueKey(item.id))
              .fadeIn(duration: 300.ms)
              .slideX(begin: 0.2, end: 0, duration: 300.ms, curve: Curves.easeOut);
        },
      ),
    );
  }

  Widget _buildAddQuickAccessCard(Color sage, Color surface, Color textColor) {
    final isDark = _settings.isDarkMode;

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
        _showAddQuickAccessSheet(sage, surface, textColor);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? sage.withOpacity(0.12) : const Color(0xFFE8E7E0),
            width: 1,
          ),
          boxShadow: [
            if (!isDark)
              const BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, color: sage, size: 16),
            const SizedBox(width: 6),
            Text(
              "Tambah",
              style: TextStyle(
                color: isDark ? textColor.withOpacity(0.6) : const Color(0xFF5A5F56),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessItemCard(
      QuickAccessItem item, Color sage, Color surface, Color textColor) {
    final isDark = _settings.isDarkMode;

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.lightImpact();
        _navigateQuickAccessItem(item);
      },
      onLongPress: () {
        if (_settings.hapticEnabled) HapticFeedback.mediumImpact();
        _showRemoveQuickAccessDialog(item, sage, surface, textColor);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? sage.withOpacity(0.12) : const Color(0xFFE8E7E0),
            width: 1,
          ),
          boxShadow: [
            if (!isDark)
              const BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon, color: item.accentColor, size: 15),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                item.title,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateQuickAccessItem(QuickAccessItem item) {
    switch (item.type) {
      case 'surah':
        final number = int.tryParse(item.data['number']?.toString() ?? '0') ?? 0;
        final name = item.data['name'] ?? item.data['name_latin'] ?? item.title;
        final revelation = item.data['revelation'] ?? '';
        Navigator.push(
          context,
          buildSlideRoute(DetailSurahPage(
            surahNumber: number,
            surahName: name,
            revelation: revelation,
          )),
        );
        break;
      case 'doa':
        Navigator.push(
          context,
          buildSlideRoute(DetailDoaPage(doaData: item.data)),
        );
        break;
      case 'sholat':
        Navigator.push(
          context,
          buildSlideRoute(DetailSholatPage(sholatData: item.data)),
        );
        break;
      case 'asmaul_husna':
        Navigator.push(
          context,
          buildSlideRoute(const AsmaulHusnaPage()),
        );
        break;
    }
  }

  void _showRemoveQuickAccessDialog(
      QuickAccessItem item, Color sage, Color surface, Color textColor) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Hapus dari Quick Access?",
          style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
        ),
        content: Text(
          '"${item.title}" akan dihapus dari Quick Access.',
          style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Batal", style: TextStyle(color: textColor.withOpacity(0.4))),
          ),
          TextButton(
            onPressed: () {
              _quickAccess.removeItem(item.id);
              Navigator.pop(ctx);
              showTopNotification(context, "Dihapus dari Quick Access");
            },
            child: Text("Hapus", style: TextStyle(color: sage)),
          ),
        ],
      ),
    );
  }

  void _showEditQuickAccessSheet(Color sage, Color surface, Color textColor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => _EditQuickAccessSheet(
        items: _quickAccess.items,
        sage: sage,
        surface: surface,
        textColor: textColor,
        onRemove: (id) {
          _quickAccess.removeItem(id);
        },
      ),
    );
  }

  void _showAddQuickAccessSheet(Color sage, Color surface, Color textColor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => _AddQuickAccessSheet(
        searchData: _searchData,
        quickAccess: _quickAccess,
        sage: sage,
        surface: surface,
        textColor: textColor,
        onAdded: () {
          showTopNotification(context, "Ditambahkan ke Quick Access");
        },
      ),
    );
  }

  Widget _buildGuestHistory(Color sage, Color surface, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: sage.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.account_circle_outlined, color: sage, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Mode Tamu",
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: textColor)),
                const SizedBox(height: 2),
                Text("Login untuk melihat riwayat",
                    style: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: () {
              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
              Navigator.push(context, buildSlideRoute(const LoginPage()));
            },
            style: FilledButton.styleFrom(
              backgroundColor: sage.withOpacity(0.15),
              foregroundColor: sage,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text("Login",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // Dialog Saran untuk user yang sudah login
  void _showFeedbackDialog(
      BuildContext context, Color sage, Color surface, String email) {
    final controller = TextEditingController();
    final textColor = _settings.textColor;
    final isDark = _settings.isDarkMode;
    final inputBg = isDark ? const Color(0xFF1A1C19) : const Color(0xFFEAEAEA);
    final onSageColor = isDark ? const Color(0xFF1A1C19) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: textColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text("Kirim Saran & Masukan",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor)),
            Text("Email: $email",
                style: TextStyle(color: sage, fontSize: 12)),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu...",
                    hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
                    filled: true,
                    fillColor: inputBg,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: () => _submitFeedback(controller.text),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  "Kirim Sekarang",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Dialog Saran untuk tamu — notif harap login saat kirim
  void _showGuestFeedbackDialog(
      BuildContext context, Color sage, Color surface) {
    final controller = TextEditingController();
    final textColor = _settings.textColor;
    final isDark = _settings.isDarkMode;
    final inputBg = isDark ? const Color(0xFF1A1C19) : const Color(0xFFEAEAEA);
    final onSageColor = isDark ? const Color(0xFF1A1C19) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: textColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text("Kirim Saran & Masukan",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor)),
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Colors.orangeAccent, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Kamu perlu login untuk mengirim saran",
                      style: TextStyle(
                          color: Colors.orangeAccent.withOpacity(0.9),
                          fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu dulu...",
                    hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
                    filled: true,
                    fillColor: inputBg,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(context,
                      buildSlideRoute(const LoginPage()));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  "Login untuk Kirim Saran",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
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

// ─── Edit Quick Access Sheet ──────────────────────────────────────────────────
class _EditQuickAccessSheet extends StatefulWidget {
  final List<QuickAccessItem> items;
  final Color sage;
  final Color surface;
  final Color textColor;
  final Function(String id) onRemove;

  const _EditQuickAccessSheet({
    required this.items,
    required this.sage,
    required this.surface,
    required this.textColor,
    required this.onRemove,
  });

  @override
  State<_EditQuickAccessSheet> createState() => _EditQuickAccessSheetState();
}

class _EditQuickAccessSheetState extends State<_EditQuickAccessSheet> {
  late List<QuickAccessItem> _localItems;

  @override
  void initState() {
    super.initState();
    _localItems = List.from(widget.items);
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = AppSettings().isDarkMode ? const Color(0xFF1A1C19) : const Color(0xFFF0F2F0);
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: widget.textColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "Edit Quick Access",
            style: TextStyle(
              color: widget.textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Tekan ikon hapus untuk menghapus item",
            style: TextStyle(
              color: widget.textColor.withOpacity(0.4),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          if (_localItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  "Belum ada item",
                  style: TextStyle(color: widget.textColor.withOpacity(0.3)),
                ),
              ),
            )
          else
            ...List.generate(_localItems.length, (i) {
              final item = _localItems[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(item.icon, color: item.accentColor.withOpacity(0.7), size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          color: widget.textColor.withOpacity(0.8),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        widget.onRemove(item.id);
                        setState(() {
                          _localItems.removeAt(i);
                        });
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.remove_circle_outline_rounded,
                          color: Colors.redAccent.withOpacity(0.7),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Add Quick Access Sheet ──────────────────────────────────────────────────
class _AddQuickAccessSheet extends StatefulWidget {
  final List<Map<String, dynamic>> searchData;
  final QuickAccessService quickAccess;
  final Color sage;
  final Color surface;
  final Color textColor;
  final VoidCallback onAdded;

  const _AddQuickAccessSheet({
    required this.searchData,
    required this.quickAccess,
    required this.sage,
    required this.surface,
    required this.textColor,
    required this.onAdded,
  });

  @override
  State<_AddQuickAccessSheet> createState() => _AddQuickAccessSheetState();
}

class _AddQuickAccessSheetState extends State<_AddQuickAccessSheet> {
  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  final _searchController = TextEditingController();

  static const _categories = ['Semua', 'Surat', 'Doa', 'Sholat Sunnah', 'Asmaul Husna'];

  /// Map search data type strings to our Quick Access type strings.
  String _toQuickAccessType(String searchType) {
    switch (searchType) {
      case 'Surah':
        return 'surah';
      case 'Doa':
        return 'doa';
      case 'Sholat':
        return 'sholat';
      case 'Asmaul Husna':
        return 'asmaul_husna';
      default:
        return searchType.toLowerCase();
    }
  }

  /// Generate a unique ID for the item.
  String _generateId(Map<String, dynamic> item) {
    final type = _toQuickAccessType(item['type'] ?? '');
    final title = (item['title'] ?? '').toString().toLowerCase().replaceAll(' ', '_');
    if (item['data'] != null && item['data']['number'] != null) {
      return '${type}_${item['data']['number']}';
    }
    if (item['data'] != null && item['data']['id'] != null) {
      return '${type}_${item['data']['id']}';
    }
    return '${type}_$title';
  }

  /// Filter the search data based on category and search query.
  List<Map<String, dynamic>> get _filteredItems {
    // Only show content items, not Menu items
    var items = widget.searchData.where((item) {
      final type = item['type']?.toString() ?? '';
      return type != 'Menu';
    }).toList();

    // Category filter
    if (_selectedCategory != 'Semua') {
      items = items.where((item) {
        final type = item['type']?.toString() ?? '';
        switch (_selectedCategory) {
          case 'Surat':
            return type == 'Surah';
          case 'Doa':
            return type == 'Doa';
          case 'Sholat Sunnah':
            return type == 'Sholat';
          case 'Asmaul Husna':
            return type == 'Asmaul Husna';
          default:
            return true;
        }
      }).toList();
    }

    // Search filter
    if (_searchQuery.trim().isNotEmpty) {
      items = items.where((item) {
        return SearchHelper.matchesGeneral(
          _searchQuery,
          title: (item['title'] ?? '').toString(),
          searchKey: (item['searchKey'] ?? '').toString(),
          category: (item['type'] ?? '').toString(),
          data: item['data'] as Map<String, dynamic>?,
        );
      }).toList();
    }

    return items;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final sheetHeight = MediaQuery.of(context).size.height * 0.7;
    final isDark = AppSettings().isDarkMode;
    final itemBg = isDark ? const Color(0xFF1A1C19) : const Color(0xFFF0F2F0);

    return SizedBox(
      height: sheetHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 24, right: 24, top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: widget.textColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Title
            Text(
              "Tambah ke Quick Access",
              style: TextStyle(
                color: widget.textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Search field
            Container(
              height: 42,
              decoration: BoxDecoration(
                color: itemBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: widget.sage.withOpacity(0.12),
                  width: 1,
                ),
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: widget.textColor, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Cari surah, doa...',
                  hintStyle: TextStyle(color: widget.textColor.withOpacity(0.3), fontSize: 13),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: widget.sage.withOpacity(0.5),
                    size: 18,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),
            const SizedBox(height: 12),

            // Category filter chips
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final cat = _categories[i];
                  final isActive = _selectedCategory == cat;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategory = cat),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: isActive
                            ? widget.sage.withOpacity(0.2)
                            : itemBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isActive
                              ? widget.sage.withOpacity(0.4)
                              : widget.sage.withOpacity(0.08),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        cat,
                        style: TextStyle(
                          color: isActive
                              ? widget.sage
                              : widget.textColor.withOpacity(0.5),
                          fontSize: 12,
                          fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Items list
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 48,
                            color: widget.textColor.withOpacity(0.15),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "Tidak ditemukan",
                            style: TextStyle(
                              color: widget.textColor.withOpacity(0.3),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemBuilder: (ctx, i) {
                        final item = filtered[i];
                        final itemId = _generateId(item);
                        final isAdded = widget.quickAccess.hasItem(itemId);
                        final type = item['type']?.toString() ?? '';

                        // Get icon for the type
                        IconData typeIcon;
                        Color typeColor;
                        switch (type) {
                          case 'Surah':
                            typeIcon = Icons.auto_stories;
                            typeColor = const Color(0xFFB2C8BA);
                            break;
                          case 'Doa':
                            typeIcon = Icons.self_improvement_rounded;
                            typeColor = const Color(0xFFD2E0FB);
                            break;
                          case 'Sholat':
                            typeIcon = Icons.mosque;
                            typeColor = const Color(0xFFFFE5E5);
                            break;
                          case 'Asmaul Husna':
                            typeIcon = Icons.tag_rounded;
                            typeColor = const Color(0xFFEADFB4);
                            break;
                          case 'PR 13':
                            typeIcon = Icons.spa_rounded;
                            typeColor = const Color(0xFFCDE8E5);
                            break;
                          default:
                            typeIcon = Icons.star_rounded;
                            typeColor = const Color(0xFFB2C8BA);
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: itemBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: typeColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(typeIcon,
                                    color: typeColor.withOpacity(0.7),
                                    size: 16),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['title']?.toString() ?? '',
                                      style: TextStyle(
                                        color:
                                            widget.textColor.withOpacity(0.85),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      type,
                                      style: TextStyle(
                                        color:
                                            widget.textColor.withOpacity(0.35),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: isAdded
                                    ? null
                                    : () {
                                        final qaItem = QuickAccessItem(
                                          id: itemId,
                                          title:
                                              item['title']?.toString() ?? '',
                                          type: _toQuickAccessType(type),
                                          data: Map<String, dynamic>.from(
                                              item['data'] ?? {}),
                                        );
                                        widget.quickAccess.addItem(qaItem);
                                        setState(() {});
                                        widget.onAdded();
                                      },
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isAdded
                                        ? widget.sage.withOpacity(0.15)
                                        : widget.sage.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isAdded
                                        ? Icons.check_rounded
                                        : Icons.add_rounded,
                                    color: isAdded
                                        ? widget.sage
                                        : widget.sage.withOpacity(0.6),
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}


import 'dart:async';
import 'dart:convert';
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

  static const _sageColor = Color(0xFFB2C8BA);
  static const _emeraldColor = Color(0xFF3F6A58);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: MyApp.navigatorKey,
      title: 'Kita 46.2',
      themeMode: _settings.themeMode,
      // ── Dark Theme (existing) ──
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _sageColor,
          brightness: Brightness.dark,
          surface: const Color(0xFF1A1C19),
          onSurface: const Color(0xFFE2E3DD),
        ),
        scaffoldBackgroundColor: const Color(0xFF1A1C19),
        fontFamily: 'Roboto',
      ),
      // ── Light Theme ──
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2D5A43),
          brightness: Brightness.light,
          surface: const Color(0xFFF8F7F2),
          onSurface: const Color(0xFF1A1C19),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F7F2),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF8F7F2),
          foregroundColor: Color(0xFF1A1C19),
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFFFF),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE8E7E0), width: 1),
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
  final PageController _headerPageCtrl = PageController();
  int _headerPageIndex = 0;
  StreamSubscription<Uri?>? _widgetClickSub;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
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
    _headerPageCtrl.dispose();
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
                  children: [
                    Text(
                      "Menu",
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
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
      // FAB Saran — Bisa diakses tamu juga
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_settings.hapticEnabled) HapticFeedback.lightImpact();
          final user = FirebaseAuth.instance.currentUser;
          if (user != null && !user.isAnonymous) {
            _showFeedbackDialog(
                context, sageColor, surfaceColor, user.email ?? '');
          } else {
            _showGuestFeedbackDialog(context, sageColor, surfaceColor);
          }
        },
        backgroundColor: surfaceColor,
        elevation: _settings.isDarkMode ? 0 : 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: _settings.isDarkMode
                ? sageColor.withOpacity(0.2)
                : const Color(0xFFE8E7E0),
            width: 1,
          ),
        ),
        icon: Icon(Icons.chat_bubble_outline_rounded, color: sageColor, size: 20),
        label: Text("Saran",
            style: TextStyle(
                color: sageColor, fontSize: 13, fontWeight: FontWeight.bold)),
      ),
    );
  }

  // ─── Header Carousel & Slides ───────────────────────────────────────────────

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

          // 2. High-Contrast Gradient Scrim (Identical model for both modes)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.45),
                    Colors.black.withOpacity(0.30),
                    Colors.black.withOpacity(0.65),
                    bgColor,
                  ],
                  stops: const [0.0, 0.4, 0.8, 1.0],
                ),
              ),
            ),
          ),

          // 2. Content overlay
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
                      // Search Bar Glassmorphism / Milk Card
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
                                  ? surfaceColor.withOpacity(0.7)
                                  : Colors.white.withOpacity(0.92),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isDark
                                    ? sageColor.withOpacity(0.25)
                                    : const Color(0xFFE2E0D8),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(isDark ? 0.2 : 0.08),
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
                                  style: TextStyle(
                                    color: isDark
                                        ? textColor.withOpacity(0.6)
                                        : const Color(0xFF555952),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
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
                              ? surfaceColor.withOpacity(0.7)
                              : Colors.white.withOpacity(0.92),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? sageColor.withOpacity(0.25)
                                : const Color(0xFFE2E0D8),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(isDark ? 0.2 : 0.08),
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
                                  ? textColor.withOpacity(0.9)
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

                // Carousel PageView (Slide 1: Jadwal Sholat & Slide 2: Riwayat)
                Expanded(
                  child: PageView(
                    controller: _headerPageCtrl,
                    onPageChanged: (idx) {
                      setState(() {
                        _headerPageIndex = idx;
                      });
                    },
                    children: [
                      // Slide 1: Sholat & Hijriyah
                      _buildPrayerSlide(
                        sageColor: sageColor,
                        surfaceColor: surfaceColor,
                        textColor: textColor,
                        theme: theme,
                        nextPrayer: nextPrayer,
                      ),

                      // Slide 2: Riwayat
                      _buildHistorySlide(
                        sageColor: sageColor,
                        surfaceColor: surfaceColor,
                        textColor: textColor,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // 2 Dots Indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(2, (idx) {
                    final isActive = _headerPageIndex == idx;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: isActive ? 22 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isActive
                            ? sageColor
                            : Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerSlide({
    required Color sageColor,
    required Color surfaceColor,
    required Color textColor,
    required MosqueThemeData theme,
    required Map<String, String> nextPrayer,
  }) {
    final formattedCountdown = _prayerService.getFormattedCountdown();
    final hijriDate = _prayerService.getHijriDateString();
    final cityName = _prayerService.selectedCity.name;
    final provinceName = _prayerService.selectedCity.province;
    final prayerName = nextPrayer['name'] ?? 'Subuh';
    final prayerTime = nextPrayer['time'] ?? '04:40';
    final progress = _prayerService.getProgressToNextPrayer();
    const textShadows = [
      Shadow(
        color: Color(0xCC000000),
        blurRadius: 6,
        offset: Offset(0, 1),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // ── 1. Top Row: Tanggal & Lokasi (Sejajar, Clean, Tanpa Kotak Pil) ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Tanggal Hijriyah
              Flexible(
                child: Text(
                  hijriDate,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    shadows: textShadows,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),

              // Lokasi Kota + Dropdown (Teks Clean)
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
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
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

          // ── 2. Middle: Nama Sholat & Jam Sholat (Besar) ──
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                prayerName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                  shadows: textShadows,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                prayerTime,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1.0,
                  height: 1.05,
                  shadows: [
                    Shadow(
                      color: Color(0xE6000000),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── 3. Bottom: Countdown (Ukuran Medium di Atas Garis) & Garis Progress Bar ──
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Countdown di Atas Garis (Ukuran Medium)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 14,
                    color: sageColor,
                    shadows: textShadows,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    formattedCountdown,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                      shadows: textShadows,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'lagi',
                    style: TextStyle(
                      color: sageColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      shadows: textShadows,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Garis Progress Bar (Di Bawah Countdown)
              Container(
                height: 4,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0.01, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: sageColor,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: sageColor.withOpacity(0.5),
                          blurRadius: 4,
                          spreadRadius: 0.5,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySlide({
    required Color sageColor,
    required Color surfaceColor,
    required Color textColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: StreamBuilder<DocumentSnapshot>(
        stream: DatabaseService().userHistory,
        builder: (context, snapshot) {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null || user.isAnonymous) {
            return _buildGuestCarouselHistory(sageColor, surfaceColor, textColor);
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return _buildPlaceholderCarouselHistory(surfaceColor, textColor);
          }

          var data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          var surahDataRaw = data['last_read_surah'];
          int lastSurahNum =
              surahDataRaw is Map ? (surahDataRaw['number'] ?? 0) : 0;
          String surahName =
              surahDataRaw is Map ? (surahDataRaw['name'] ?? "-") : "-";
          int lastAyah =
              surahDataRaw is Map ? (surahDataRaw['ayah'] ?? 0) : 0;
          String lastPrTitle = data['last_pr13_title'] ?? '-';
          int rawPrCount = (data['last_pr13_count'] ?? 0).toInt();
          String? lastPrDate = data['last_pr13_date'] as String?;
          final now = DateTime.now();
          final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          int lastCount = (lastPrDate == today) ? rawPrCount : 0;

          final isDark = _settings.isDarkMode;

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? surfaceColor.withOpacity(0.85) : Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? sageColor.withOpacity(0.25) : const Color(0xFFE2E0D8),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.2 : 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_rounded, size: 14, color: sageColor),
                    const SizedBox(width: 6),
                    Text(
                      "RIWAYAT TERAKHIR",
                      style: TextStyle(
                        color: sageColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _historySubCard(
                        "AL-QUR'AN",
                        lastAyah > 0 ? "$surahName: $lastAyah" : surahName,
                        "Lanjut Baca →",
                        Icons.auto_stories,
                        surfaceColor,
                        textColor,
                        sageColor,
                        () {
                          if (lastSurahNum > 0) {
                            Navigator.push(
                              context,
                              buildSlideRoute(DetailSurahPage(
                                surahNumber: lastSurahNum,
                                surahName: surahName,
                                revelation: '',
                              )),
                            );
                          }
                        },
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 55,
                      color: textColor.withOpacity(0.12),
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    Expanded(
                      child: _historySubCard(
                        "PR 13",
                        lastPrTitle,
                        "Count: ${lastCount}x →",
                        Icons.spa_rounded,
                        surfaceColor,
                        textColor,
                        sageColor,
                        () {
                          if (lastPrTitle != '-') {
                            final prMatch = _searchData.firstWhere(
                              (item) =>
                                  item['type'] == 'PR 13' &&
                                  item['title'] == lastPrTitle,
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
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGuestCarouselHistory(
      Color sageColor, Color surfaceColor, Color textColor) {
    final isDark = _settings.isDarkMode;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? surfaceColor.withOpacity(0.85) : Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? sageColor.withOpacity(0.2) : const Color(0xFFE2E0D8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: sageColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.person_outline_rounded, color: sageColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Mode Tamu",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Login untuk menyimpan riwayat otomatis",
                  style: TextStyle(
                    color: isDark ? textColor.withOpacity(0.5) : const Color(0xFF5A5F56),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              if (_settings.hapticEnabled) HapticFeedback.lightImpact();
              Navigator.push(context, buildSlideRoute(const LoginPage()));
            },
            style: TextButton.styleFrom(
              foregroundColor: sageColor,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text("Login",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderCarouselHistory(
      Color surfaceColor, Color textColor) {
    final isDark = _settings.isDarkMode;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? surfaceColor.withOpacity(0.85) : Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2E0D8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_stories_outlined,
                color: isDark ? textColor.withOpacity(0.3) : const Color(0xFF888B84), size: 20),
            const SizedBox(width: 10),
            Text(
              "Belum ada riwayat bacaan",
              style: TextStyle(
                color: isDark ? textColor.withOpacity(0.4) : const Color(0xFF6B7066),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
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
    final primaryBtnBg = isDark ? sageColor : const Color(0xFF1E3A2F);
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
              color: isDark ? sageColor : const Color(0xFF1E3A2F),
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
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Dapatkan pengingat waktu sholat.",
                  style: TextStyle(
                    color: textColor.withOpacity(0.6),
                    fontSize: 11.5,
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
                style: TextStyle(
                  color: primaryBtnText,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Bento Tile Box Menu (Opsi 3) ──────────────────────────────────────────

  Widget _buildBentoGridMenu(
      BuildContext context, Color sage, Color surface, Color textColor) {
    final menuItems = [
      {
        'title': "Al-Qur'an",
        'icon': Icons.menu_book_rounded,
        'color': sage,
        'page': const DaftarSurahPage(),
      },
      {
        'title': "PR 13",
        'icon': Icons.spa_rounded,
        'color': sage,
        'page': const Pr13Page(),
      },
      {
        'title': "Doa Harian",
        'icon': Icons.self_improvement_rounded,
        'color': sage,
        'page': const KumpulanDoaPage(),
      },
      {
        'title': "Asmaul Husna",
        'icon': Icons.tag_rounded,
        'color': sage,
        'page': const AsmaulHusnaPage(),
      },
      {
        'title': "Sholat Sunnah",
        'icon': Icons.mosque_rounded,
        'color': sage,
        'page': const SholatSunnahPage(),
      },
      {
        'title': "Murottal",
        'icon': Icons.headphones_rounded,
        'color': sage,
        'page': const MurottalPage(),
      },
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[0],
                surfaceColor: surface,
                textColor: textColor,
                index: 0,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[1],
                surfaceColor: surface,
                textColor: textColor,
                index: 1,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[2],
                surfaceColor: surface,
                textColor: textColor,
                index: 2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[3],
                surfaceColor: surface,
                textColor: textColor,
                index: 3,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[4],
                surfaceColor: surface,
                textColor: textColor,
                index: 4,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildBentoTile(
                context: context,
                item: menuItems[5],
                surfaceColor: surface,
                textColor: textColor,
                index: 5,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBentoTile({
    required BuildContext context,
    required Map<String, dynamic> item,
    required Color surfaceColor,
    required Color textColor,
    required int index,
  }) {
    final title = item['title'] as String;
    final icon = item['icon'] as IconData;
    final color = item['color'] as Color;
    final page = item['page'] as Widget;
    final isDark = _settings.isDarkMode;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? color.withOpacity(0.18) : const Color(0xFFE8E7E0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.25)
                : const Color(0x0C000000),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            if (_settings.hapticEnabled) HapticFeedback.lightImpact();
            Navigator.push(context, buildSlideRoute(page));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(isDark ? 0.12 : 0.09),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.withOpacity(isDark ? 0.2 : 0.15),
                      width: 1,
                    ),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 60 + index * 35))
        .fadeIn(duration: 300.ms)
        .scale(begin: const Offset(0.92, 0.92), curve: Curves.easeOutBack);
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

                    // Search field
                    TextField(
                      onChanged: (val) {
                        setModalState(() {
                          query = val;
                        });
                      },
                      style: TextStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "Cari nama kota / provinsi...",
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
                          final isSelected =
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
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.2,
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
                  style: TextStyle(
                    color: sage,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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


import 'dart:async';
import 'dart:convert';
import 'quick_access_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'services/pr13_progress_service.dart';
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
import 'notes_list_page.dart';
import 'notes_service.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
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
import 'utils/quran_text_helper.dart';
import 'utils/search_helper.dart';
import 'utils/auth_guard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Aktifkan tampilan fullscreen edge-to-edge (tembus status bar & gesture bar)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  // Inisialisasi esensial paralel sebelum render frame pertama
  // (JustAudioBackground WAJIB diinisialisasi sebelum runApp() untuk mencegah crash native)
  await Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    AppSettings().loadSettings(),
    AppHaptics.init(),
    MurottalAudioService().ensureInitialized().catchError((e) {
      debugPrint('[MurottalAudioService] pre-runApp init error: $e');
    }),
  ]);

  // Batasi cache offline Firestore ke 15 MB agar penyimpanan HP tetap hemat
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: 15 * 1024 * 1024,
    );
  } catch (e) {
    debugPrint('[Firestore] settings error: $e');
  }

  // Langsung tampilkan frame UI pertama (Splash Screen) tanpa memblokir
  runApp(const MyApp());

  // Inisialisasi servis latar belakang secara non-blocking
  unawaited(_initBackgroundServices());
}

Future<void> _initBackgroundServices() async {
  try {
    await Future.wait([
      PrayerNotificationService().init().catchError((e) {
        debugPrint('[PrayerNotificationService] init error: $e');
      }),
      MurottalAudioService().cleanupTemporaryAudioCache().catchError((e) {
        debugPrint('[MurottalAudioService] cache cleanup error: $e');
      }),
      WidgetService.registerBackgroundCallback().catchError((e) {
        debugPrint('[WidgetService] registerBackgroundCallback error: $e');
      }),
    ]);
  } catch (e) {
    debugPrint('[BackgroundServices] init error: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final AppSettings _settings = AppSettings();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings.addListener(_onSettingsChange);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settings.removeListener(_onSettingsChange);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(Pr13ProgressService.checkAndApplyAutoReset());
      final notifService = PrayerNotificationService();
      if (notifService.isInitialized && notifService.notificationsEnabled) {
        unawaited(notifService.rescheduleAllPrayerNotifications());
      }
    }
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final palette = _settings.activePalette;
    final darkAccent = _settings.themeColorKey == 'custom'
        ? _settings.activeAccentColor
        : palette.primary;
    final lightAccent = _settings.themeColorKey == 'custom'
        ? _settings.activeAccentColor
        : HSLColor.fromColor(palette.primary)
            .withLightness(0.38)
            .withSaturation(
              HSLColor.fromColor(palette.primary).saturation.clamp(0.06, 0.34),
            )
            .toColor();

    return MaterialApp(
      navigatorKey: MyApp.navigatorKey,
      title: 'Saka',
      themeMode: _settings.themeMode,
      // ── Dark Theme (Muted Editorial — Tanpa Auto-Neon Material 3) ──
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: darkAccent,
          brightness: Brightness.dark,
          primary: darkAccent,
          onPrimary: const Color(0xFF1A1C19),
          primaryContainer: darkAccent.withValues(alpha: 0.18),
          onPrimaryContainer: darkAccent,
          secondary: palette.secondary,
          onSecondary: const Color(0xFF1A1C19),
          secondaryContainer: const Color(0xFF282C26),
          onSecondaryContainer: AppSettings.darkTextPrimary,
          tertiary: palette.tertiary,
          onTertiary: const Color(0xFF1A1C19),
          tertiaryContainer: const Color(0xFF2B2E29),
          onTertiaryContainer: AppSettings.darkTextPrimary,
          surface: AppSettings.darkBgNeutral,
          surfaceContainerLowest: const Color(0xFF161815),
          surfaceContainerLow: const Color(0xFF1E211D),
          surfaceContainer: AppSettings.darkSurfaceNeutral,
          surfaceContainerHigh: const Color(0xFF292C27),
          surfaceContainerHighest: const Color(0xFF30342E),
          onSurface: AppSettings.darkTextPrimary,
          onSurfaceVariant: AppSettings.darkTextMuted,
        ),
        scaffoldBackgroundColor: AppSettings.darkBgNeutral,
        textTheme: AppTypography.createTextTheme(AppSettings.darkTextPrimary),
        appBarTheme: AppBarTheme(
          backgroundColor: AppSettings.darkBgNeutral,
          foregroundColor: AppSettings.darkTextPrimary,
          elevation: 0,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          titleTextStyle: AppTypography.title(
            size: 20,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppSettings.darkTextPrimary,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppSettings.darkSurfaceNeutral,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide.none,
          ),
        ),
      ),
      // ── Light Theme (Kertas Hangat Editorial — Tanpa Auto-Neon Material 3) ──
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: lightAccent,
          brightness: Brightness.light,
          primary: lightAccent,
          onPrimary: const Color(0xFFF5F1E8),
          primaryContainer: lightAccent.withValues(alpha: 0.14),
          onPrimaryContainer: lightAccent,
          secondary: palette.secondary,
          onSecondary: const Color(0xFFF5F1E8),
          secondaryContainer: const Color(0xFFE5DFD0),
          onSecondaryContainer: AppSettings.lightTextPrimary,
          tertiary: palette.tertiary,
          onTertiary: AppSettings.lightTextPrimary,
          tertiaryContainer: const Color(0xFFE8E2D4),
          onTertiaryContainer: AppSettings.lightTextPrimary,
          surface: AppSettings.lightBgNeutral,
          surfaceContainerLowest: const Color(0xFFFAF7F0),
          surfaceContainerLow: const Color(0xFFF0EBE0),
          surfaceContainer: AppSettings.lightSurfaceNeutral,
          surfaceContainerHigh: const Color(0xFFE4DDD0),
          surfaceContainerHighest: const Color(0xFFDDD5C6),
          onSurface: AppSettings.lightTextPrimary,
          onSurfaceVariant: AppSettings.lightTextMuted,
        ),
        scaffoldBackgroundColor: AppSettings.lightBgNeutral,
        textTheme: AppTypography.createTextTheme(AppSettings.lightTextPrimary),
        appBarTheme: AppBarTheme(
          backgroundColor: AppSettings.lightBgNeutral,
          foregroundColor: AppSettings.lightTextPrimary,
          elevation: 0,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          titleTextStyle: AppTypography.title(
            size: 20,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppSettings.lightTextPrimary,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppSettings.lightSurfaceNeutral,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide.none,
          ),
        ),
      ),
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginPage(),
      },
      builder: (context, child) {
        return child ?? const SizedBox.shrink();
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

// ─── Contextual Page Route Helpers (60-120 FPS Natural Motion) ───────────────

/// 1. Shared Axis Z / Zoom-Fade Halus (Menu & Kartu Utama dari Beranda)
PageRoute<T> buildScaleFadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (_, animation, __, child) {
      final isReversing = animation.status == AnimationStatus.reverse;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final scale = Tween<double>(
        begin: isReversing ? 0.95 : 0.94,
        end: 1.0,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

/// 2. Muncul Lembut dari Bawah (Utilitas, Overlay, Pengaturan, & Editor)
PageRoute<T> buildVerticalFadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: const Duration(milliseconds: 290),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0.0, 0.06),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}

/// 3. Geser Horizontal + Efek Parallax (Daftar -> Halaman Detail)
PageRoute<T> buildParallaxSlideRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      final enterCurved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final exitCurved = CurvedAnimation(
        parent: secondaryAnimation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      final enterSlide = Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(enterCurved);
      final exitSlide = Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.22, 0.0),
      ).animate(exitCurved);
      final exitFade = Tween<double>(
        begin: 1.0,
        end: 0.86,
      ).animate(exitCurved);

      return SlideTransition(
        position: exitSlide,
        child: FadeTransition(
          opacity: exitFade,
          child: SlideTransition(
            position: enterSlide,
            child: child,
          ),
        ),
      );
    },
  );
}

/// 4. Cross-Fade Murni (Alur Utama: Splash, Onboarding, Auth, Login/Logout)
PageRoute<T> buildFadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: child,
      );
    },
  );
}

class _ThreeUpcomingPrayers {
  final String p1Name;
  final String p1Time;
  final String p2Name;
  final String p2Time;
  final String p3Name;
  final String p3Time;

  const _ThreeUpcomingPrayers({
    required this.p1Name,
    required this.p1Time,
    required this.p2Name,
    required this.p2Time,
    required this.p3Name,
    required this.p3Time,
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
  final PrayerNotificationService _prayerNotifService =
      PrayerNotificationService();
  final MurottalAudioService _audioService = MurottalAudioService();
  StreamSubscription<Uri?>? _widgetClickSub;
  Timer? _countdownTimer;
  final ValueNotifier<DateTime> _clockNotifier =
      ValueNotifier<DateTime>(DateTime.now());
  bool _isAdzanBannerVisible = true;
  bool get _shouldShowAdzanBanner =>
      _prayerNotifService.showAdzanPrompt && _isAdzanBannerVisible;

  @override
  void initState() {
    super.initState();
    _loadAllSearchData();
    WidgetService.refreshFromFirestore();
    unawaited(Pr13ProgressService.checkAndApplyAutoReset());
    _settings.addListener(_onSettingsChange);
    _quickAccess.addListener(_onQuickAccessChange);
    _quickAccess.loadItems();
    _prayerService.addListener(_onPrayerChange);
    _prayerService.init();
    _prayerNotifService.addListener(_onPrayerNotifChange);
    _prayerNotifService.loadSettings();
    _audioService.addListener(_onAudioChangeForWidget);
    _onAudioChangeForWidget();
    StreakService().loadStreak();
    _settingsController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    // Widget click navigation — cold start
    _checkWidgetLaunch();

    // Widget click navigation — warm start (app already running)
    _widgetClickSub = WidgetService.widgetClicked.listen(_handleWidgetClick);

    // Isolasi timer jadwal sholat ke ValueNotifier agar tidak me-rebuild seluruh Beranda
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _clockNotifier.value = DateTime.now();
    });
  }

  @override
  void dispose() {
    _settingsController.dispose();
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onQuickAccessChange);
    _prayerService.removeListener(_onPrayerChange);
    _prayerNotifService.removeListener(_onPrayerNotifChange);
    _audioService.removeListener(_onAudioChangeForWidget);
    _widgetClickSub?.cancel();
    _countdownTimer?.cancel();
    _clockNotifier.dispose();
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
    debugPrint('[WidgetClick] Handling uri: $uri');

    final action = WidgetService.parseWidgetAction(uri);

    if (action == 'surah') {
      _navigateToQuranFromWidget(uri);
    } else if (action == 'pr13') {
      _navigateToPr13FromWidget();
    } else if (action == 'murottal') {
      if (_audioService.currentSurahNumber > 0) {
        Navigator.push(
            context, buildVerticalFadeRoute(const MurottalPlayerView()));
      } else {
        Navigator.push(context, buildScaleFadeRoute(const MurottalPage()));
      }
    } else if (action == 'toggle_play') {
      unawaited(_audioService.togglePlayPauseFromWidget());
    }
  }

  void _onAudioChangeForWidget() {
    WidgetService.updateMurottalWidget(
      surahName: _audioService.currentSurahName,
      surahNumber: _audioService.currentSurahNumber,
      isPlaying: _audioService.isPlaying,
      qariName: _audioService.selectedQari.name,
      qariId: _audioService.selectedQari.id,
    );
  }

  Future<void> _navigateToPr13FromWidget() async {
    final prData = await WidgetService.getLastPr13();
    if (!mounted) return;

    final targetTitle = (prData?['title'] ?? '').toString().trim();
    if (targetTitle.isNotEmpty) {
      try {
        final rawJson = await rootBundle.loadString('assets/PR 13/pr13.json');
        final decoded = json.decode(rawJson);
        if (decoded is List) {
          final pr13List = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();

          final targetLower = targetTitle.toLowerCase();
          int matchedIndex = pr13List.indexWhere(
            (item) =>
                (item['title'] ?? '').toString().trim().toLowerCase() ==
                targetLower,
          );
          if (matchedIndex < 0) {
            matchedIndex = pr13List.indexWhere(
              (item) => (item['title'] ?? '')
                  .toString()
                  .toLowerCase()
                  .contains(targetLower),
            );
          }

          if (matchedIndex >= 0 && mounted) {
            Navigator.push(
              context,
              buildScaleFadeRoute(Pr13DetailPage(
                doaData: pr13List[matchedIndex],
                initialCount: prData?['count'] as int?,
                pr13List: pr13List,
                currentIndex: matchedIndex,
              )),
            );
            return;
          }
        }
      } catch (e) {
        debugPrint('[WidgetClick] Error loading PR 13 detail: $e');
      }
    }

    if (mounted) {
      Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
    }
  }

  Future<void> _navigateToQuranFromWidget([Uri? uri]) async {
    final surahFromUri = int.tryParse(uri?.queryParameters['surah'] ?? '');
    final ayahFromUri = int.tryParse(uri?.queryParameters['ayah'] ?? '');
    final surahData = await WidgetService.getLastReadSurah();
    if (!mounted) return;

    final int targetSurah = (surahFromUri != null && surahFromUri > 0)
        ? surahFromUri
        : ((surahData?['number'] as int?) ?? 0);
    final int? targetAyah = (ayahFromUri != null && ayahFromUri > 0)
        ? ayahFromUri
        : (surahData?['ayah'] as int?);

    if (targetSurah > 0) {
      Navigator.push(
        context,
        buildScaleFadeRoute(DetailSurahPage(
          surahNumber: targetSurah,
          surahName: (surahData?['name'] ?? '').toString(),
          revelation: '',
          initialAyah: targetAyah,
        )),
      );
    } else {
      // No reading history — open surah list
      Navigator.push(context, buildScaleFadeRoute(const DaftarSurahPage()));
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
        'icon': FlutterIslamicIcons.quran2,
        'page': const DaftarSurahPage()
      },
      {
        'title': "PR 13",
        'type': 'Menu',
        'icon': FlutterIslamicIcons.tasbih2,
        'page': const Pr13Page()
      },
      {
        'title': "Asmaul Husna",
        'type': 'Menu',
        'icon': FlutterIslamicIcons.allah99,
        'page': const AsmaulHusnaPage()
      },
      {
        'title': "Sholat Sunnah",
        'type': 'Menu',
        'icon': FlutterIslamicIcons.sajadah,
        'page': const SholatSunnahPage()
      },
      {
        'title': "Himpunan Doa",
        'type': 'Menu',
        'icon': FlutterIslamicIcons.prayingPerson,
        'page': const KumpulanDoaPage()
      },
    ]);

    Future.microtask(() async {
      try {
        final res = await rootBundle.loadString('assets/list_surah.json');
        final List list = json.decode(res);
        for (var s in list) {
          final surahNum = int.tryParse(s['number']?.toString() ?? '') ?? 0;
          final rawName = (s['name'] ?? s['name_latin'] ?? 'Surah').toString();
          final surahName = getIndonesianSurahName(surahNum, rawName);
          _searchData.add({
            'title': surahName,
            'searchKey': "surah $surahNum $surahName $rawName",
            'type': 'Surah',
            'icon': FlutterIslamicIcons.quran2,
            'data': s
          });
        }
      } catch (_) {}

      try {
        final res = await rootBundle
            .loadString('assets/Sholat sunnah/Sholatsunnah.json');
        final decoded = json.decode(res);
        void addSholatNode(dynamic node) {
          if (node is Map) {
            final sh = Map<String, dynamic>.from(node);
            _searchData.add({
              'title': (sh['title'] ?? 'Sholat').toString(),
              'type': 'Sholat',
              'icon': FlutterIslamicIcons.sajadah,
              'data': sh
            });
          } else if (node is List) {
            for (final child in node) {
              addSholatNode(child);
            }
          }
        }

        addSholatNode(decoded);
      } catch (_) {}

      try {
        final res = await rootBundle.loadString('assets/PR 13/pr13.json');
        final List list = json.decode(res);
        for (var pr in list) {
          _searchData.add({
            'title': pr['title'] ?? 'PR 13',
            'type': 'PR 13',
            'icon': FlutterIslamicIcons.tasbih2,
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
            'icon': FlutterIslamicIcons.prayingPerson,
            'data': d
          });
        }
      } catch (_) {}

      if (mounted) setState(() {});
    });
  }

  Future<void> _submitFeedback(String message) async {
    if (message.trim().isEmpty) {
      showTopNotification(context, 'Tulis pesan dulu ya!',
          bgColor: Colors.orangeAccent);
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      showTopNotification(context, 'Kamu perlu masuk untuk mengirim saran',
          bgColor: Colors.orangeAccent);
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
        showTopNotification(context, 'Gagal kirim: $e',
            bgColor: Colors.redAccent);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sageColor = _settings.sageColor;
    final bgColor = _settings.bgColor;
    final surfaceColor = _settings.surfaceColor;
    final textColor = _settings.textColor;
    final isDark = _settings.isDarkMode;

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
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),

                      // 1. TOP BAR (Search Bar + Settings Icon)
                      _buildTopBar(
                          context, colorScheme, sageColor, textColor, isDark),

                      const SizedBox(height: 16),

                      // 2. HERO JADWAL SHOLAT (Terisolasi via ValueListenableBuilder agar tidak rebuild seluruh Beranda)
                      RepaintBoundary(
                        child: ValueListenableBuilder<DateTime>(
                          valueListenable: _clockNotifier,
                          builder: (context, _, __) {
                            return _buildHeroPrayerCard(
                              context: context,
                              colorScheme: colorScheme,
                              sageColor: sageColor,
                              theme: _prayerService.getCurrentMosqueTheme(),
                              nextPrayer: _prayerService.getNextPrayer(),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 3. BANNER "AKTIFKAN ADZAN?" (One-Time Dismissible)
                      AnimatedSize(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOutCubic,
                        child: _shouldShowAdzanBanner
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _buildAdzanPromptBanner(
                                  context: context,
                                  colorScheme: colorScheme,
                                  sageColor: sageColor,
                                  textColor: textColor,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      // Mini Player Murottal (hanya tampil saat murottal aktif)
                      const GlobalMiniPlayer(),

                      // 4. BAGIAN RIWAYAT / LANJUTKAN — COMPACT
                      _buildCompactResumeSection(
                        context: context,
                        colorScheme: colorScheme,
                        sageColor: sageColor,
                        textColor: textColor,
                      ),

                      const SizedBox(height: 16),

                      // 5. MENU UTAMA — HANDMADE BENTO GRID
                      _buildBentoMenuGrid(
                        context: context,
                        colorScheme: colorScheme,
                      ),

                      const SizedBox(height: 16),

                      // 6. BAGIAN "AKSES CEPAT"
                      _buildQuickAccessSection(
                          sageColor, surfaceColor, textColor),

                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Header Prayer Helper ──────────────────────────────────────────────────

  _ThreeUpcomingPrayers _getThreeUpcomingPrayers(String currentNextPrayerName) {
    const prayers = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];
    final prayerTimes = _prayerService.getPrayerTimes();
    int idx = prayers.indexOf(currentNextPrayerName);
    if (idx == -1) idx = 0;

    final p1Idx = idx;
    final p2Idx = (idx + 1) % prayers.length;
    final p3Idx = (idx + 2) % prayers.length;

    final p1Name = prayers[p1Idx];
    final p2Name = prayers[p2Idx];
    final p3Name = prayers[p3Idx];

    return _ThreeUpcomingPrayers(
      p1Name: p1Name,
      p1Time: prayerTimes[p1Name] ?? '--:--',
      p2Name: p2Name,
      p2Time: prayerTimes[p2Name] ?? '--:--',
      p3Name: p3Name,
      p3Time: prayerTimes[p3Name] ?? '--:--',
    );
  }

  // ─── 1. TOP BAR (Row, spacing 12px) ─────────────────────────────────────────
  Widget _buildTopBar(
    BuildContext context,
    ColorScheme colorScheme,
    Color sageColor,
    Color textColor,
    bool isDark,
  ) {
    return Row(
      children: [
        // Kiri: Search bar berbentuk pill penuh (BorderRadius.circular(999)), tinggi 48px, flat matte tanpa border
        Expanded(
          child: GestureDetector(
            onTap: () {
              if (_settings.hapticEnabled) AppHaptics.light();
              Navigator.push(
                context,
                buildVerticalFadeRoute(SearchPage(searchData: _searchData)),
              );
            },
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Cari surah, doa...',
                    style: AppTypography.body(
                      size: 14,
                      weight: FontWeight.w400,
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Kanan: Tombol pengaturan berbentuk lingkaran penuh (48x48)
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: RotationTransition(
              turns: _settingsController,
              child: Icon(
                Icons.settings_outlined,
                color: colorScheme.onSurfaceVariant,
                size: 21,
              ),
            ),
            onPressed: () async {
              if (_settings.hapticEnabled) AppHaptics.light();
              _settingsController.forward(from: 0.0);
              await Future.delayed(const Duration(milliseconds: 250));
              if (context.mounted) {
                Navigator.push(
                  context,
                  buildVerticalFadeRoute(const SettingsPage()),
                );
              }
            },
          ),
        ),
      ],
    );
  }

  // ─── 2. HERO JADWAL SHOLAT (Container rounded radius 28, tinggi ~230px) ─────
  Widget _buildHeroPrayerCard({
    required BuildContext context,
    required ColorScheme colorScheme,
    required Color sageColor,
    required MosqueThemeData theme,
    required Map<String, String> nextPrayer,
  }) {
    final isDark = _settings.isDarkMode;
    final hijriDate = _prayerService.getHijriDateString();
    final cityName = _prayerService.selectedCity.name;
    final provinceName = _prayerService.selectedCity.province;
    final locationDisplay =
        provinceName.isNotEmpty ? '$cityName, $provinceName' : cityName;
    final prayerName = nextPrayer['name'] ?? 'Subuh';
    final threePrayers = _getThreeUpcomingPrayers(prayerName);

    return Container(
      height: 235,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Background: Foto Masjid
            Positioned.fill(
              child: Image.asset(
                theme.assetPath,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/images/BaitulMunir.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: isDark
                        ? const Color(0xFF1E2822)
                        : const Color(0xFF3B5E4B),
                  ),
                ),
              ),
            ),

            // Gradient Overlay Gelap dari Kiri / Bawah (agar teks di kiri sangat terbaca)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
                      Colors.black.withOpacity(0.85),
                      Colors.black.withOpacity(0.65),
                      Colors.black.withOpacity(0.20),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),

            // Padding dalam 20px, isi rata kiri (Column, CrossAxisAlignment.start)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Atas: Tanggal Hijriah (13sp, putih 85%) & nama kota/lokasi (13sp, putih 70%)
                  Text(
                    hijriDate,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withOpacity(0.85),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  GestureDetector(
                    onTap: () {
                      if (_settings.hapticEnabled) AppHaptics.light();
                      _showCityPickerModal(sageColor, colorScheme.surface,
                          colorScheme.onSurface);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          locationDisplay,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.70),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: Colors.white.withOpacity(0.70),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Tengah: Pill badge hitam pekat (Color(0xFF141614)) + Jam sholat besar editorial
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141614),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      "Berikutnya: ${threePrayers.p1Name}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    threePrayers.p1Time,
                    style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      letterSpacing: -1.5,
                      color: Color(0xFFF7F7F6),
                    ),
                  ),

                  const Spacer(),

                  // Bawah: Waktu sholat P2 dan P3 dipisahkan VerticalDivider tipis 26px
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // P2
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            threePrayers.p2Name,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.65),
                            ),
                          ),
                          Text(
                            threePrayers.p2Time,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),

                      // Divider tipis tinggi 26px
                      Container(
                        height: 26,
                        width: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        color: Colors.white.withOpacity(0.25),
                      ),

                      // P3
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            threePrayers.p3Name,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.65),
                            ),
                          ),
                          Text(
                            threePrayers.p3Time,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 3. BANNER "AKTIFKAN ADZAN?" (One-Time Dismissible) ─────────────────────
  Widget _buildAdzanPromptBanner({
    required BuildContext context,
    required ColorScheme colorScheme,
    required Color sageColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Aktifkan Adzan?",
                  style: AppTypography.title(
                    size: 13,
                    weight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  "Pengingat waktu sholat.",
                  style: AppTypography.body(
                    size: 11,
                    weight: FontWeight.w400,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Tombol Pill "Aktifkan"
          InkWell(
            onTap: () async {
              if (_settings.hapticEnabled) AppHaptics.medium();
              setState(() {
                _isAdzanBannerVisible = false;
              });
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
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                "Aktifkan",
                style: AppTypography.label(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: colorScheme.onPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Tombol Tutup (×) dengan Jarak Aman
          InkWell(
            onTap: () {
              if (_settings.hapticEnabled) AppHaptics.light();
              setState(() {
                _isAdzanBannerVisible = false;
              });
              _prayerNotifService.dismissPrompt();
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.close_rounded,
                color: colorScheme.onSurfaceVariant.withOpacity(0.6),
                size: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 4. BAGIAN RIWAYAT / LANJUTKAN — COMPACT ───────────────────────────────
  Widget _buildCompactResumeSection({
    required BuildContext context,
    required ColorScheme colorScheme,
    required Color sageColor,
    required Color textColor,
  }) {
    return StreamBuilder<DocumentSnapshot>(
      stream: DatabaseService().userHistory,
      builder: (context, snapshot) {
        final user = FirebaseAuth.instance.currentUser;
        final isGuest = user == null || user.isAnonymous;

        String quranSubtitle =
            isGuest ? "Masuk untuk lihat riwayat" : "Mulai Baca";
        VoidCallback onQuranTap = () {
          if (!AuthGuard.requireLogin(context)) return;
          if (_settings.hapticEnabled) AppHaptics.light();
          Navigator.push(context, buildScaleFadeRoute(const DaftarSurahPage()));
        };

        String prSubtitle = isGuest ? "Masuk untuk PR 13" : "Mulai Dzikir";
        int lastCount = 0;
        VoidCallback onPrTap = () {
          if (!AuthGuard.requireLogin(context)) return;
          if (_settings.hapticEnabled) AppHaptics.light();
          Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
        };

        if (!isGuest && snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          final surahDataRaw = data['last_read_surah'];
          final int lastSurahNum =
              surahDataRaw is Map ? (surahDataRaw['number'] ?? 0) : 0;
          final String rawSurahName =
              surahDataRaw is Map ? (surahDataRaw['name'] ?? "") : "";
          final String surahName = lastSurahNum > 0
              ? getIndonesianSurahName(lastSurahNum, rawSurahName)
              : rawSurahName;
          final int lastAyah =
              surahDataRaw is Map ? (surahDataRaw['ayah'] ?? 0) : 0;

          if (lastSurahNum > 0 && surahName.isNotEmpty) {
            quranSubtitle = lastAyah > 0 ? "$surahName • $lastAyah" : surahName;
            onQuranTap = () {
              if (_settings.hapticEnabled) AppHaptics.light();
              Navigator.push(
                context,
                buildScaleFadeRoute(DetailSurahPage(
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
          final today =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          lastCount = (lastPrDate == today) ? rawPrCount : 0;

          if (lastPrTitle.isNotEmpty && lastPrTitle != '-' && lastCount > 0) {
            prSubtitle = WidgetService.formatPr13Summary(lastPrTitle, lastCount);

            onPrTap = () {
              if (_settings.hapticEnabled) AppHaptics.light();
              final prMatch = _searchData.firstWhere(
                (item) =>
                    item['type'] == 'PR 13' && item['title'] == lastPrTitle,
                orElse: () => {},
              );
              if (prMatch.isNotEmpty) {
                Navigator.push(
                  context,
                  buildScaleFadeRoute(Pr13DetailPage(
                    doaData: prMatch['data'],
                    initialCount: lastCount,
                  )),
                );
              } else {
                Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
              }
            };
          } else {
            prSubtitle = 'Mulai Dzikir';
          }
        }

        return ValueListenableBuilder<Pr13Summary>(
          valueListenable: Pr13ProgressService.summaryNotifier,
          builder: (context, prSummary, _) {
            final String displayPrSubtitle = prSummary.displayText;
            final VoidCallback displayPrTap = () {
              if (_settings.hapticEnabled) AppHaptics.light();
              final activeTitle = prSummary.activePrTitle;
              if (prSummary.hasAnyActivity && activeTitle != null) {
                final prMatch = _searchData.firstWhere(
                  (item) =>
                      item['type'] == 'PR 13' && item['title'] == activeTitle,
                  orElse: () => {},
                );
                if (prMatch.isNotEmpty) {
                  Navigator.push(
                    context,
                    buildScaleFadeRoute(Pr13DetailPage(
                      doaData: prMatch['data'],
                      initialCount: prSummary.activeCount,
                    )),
                  );
                  return;
                }
              }
              Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
            };

            if (isGuest && !prSummary.hasAnyActivity) {
              return InkWell(
                onTap: () => AuthGuard.requireLogin(context),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: double.infinity,
                  height: 72,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Riwayat',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Masuk untuk melihat riwayat bacaan & dzikir',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              );
            }

            return SizedBox(
              height: 72,
              child: Row(
                children: [
                  // ── KARTU KIRI (Terakhir Baca Al-Qur'an) ──
                  Expanded(
                    child: InkWell(
                      onTap: onQuranTap,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 72,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Terakhir Dibaca',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              quranSubtitle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // ── KARTU KANAN (Terakhir Dzikir PR 13) ──
                  Expanded(
                    child: InkWell(
                      onTap: displayPrTap,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 72,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Dzikir PR 13',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              displayPrSubtitle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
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

  // ─── 5. MENU UTAMA — HANDMADE BENTO GRID (6 KARTU TONAL DINAMIS) ─────────────
  Widget _buildBentoMenuGrid({
    required BuildContext context,
    required ColorScheme colorScheme,
  }) {
    return Column(
      children: [
        // Row 1: Al-Qur'an & Himpunan Doa (Tinggi ~135px)
        Row(
          children: [
            // Kartu 1: Al-Qur'an (Solid Primary - Dinamis dari tema aktif)
            _buildPrimaryBentoCard(
              context: context,
              backgroundColor: colorScheme.primary,
              textColor: colorScheme.onPrimary,
              title: "Al-Qur'an",
              subtitle: '114 Surah',
              onTap: () {
                Navigator.push(
                    context, buildScaleFadeRoute(const DaftarSurahPage()));
              },
            ),
            const SizedBox(width: 12),
            // Kartu 2: Himpunan Doa (Warm Off-White)
            _buildPrimaryBentoCard(
              context: context,
              backgroundColor: const Color(0xFFEFECE6),
              textColor: const Color(0xFF141614),
              title: 'Himpunan Doa',
              subtitle: 'Doa harian',
              onTap: () {
                Navigator.push(
                    context, buildScaleFadeRoute(const KumpulanDoaPage()));
              },
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Row 2: PR 13 & Murottal (Tinggi ~94px)
        Row(
          children: [
            // Kartu 3: PR 13 (Secondary Container)
            _buildCompactBentoCard(
              context: context,
              backgroundColor: colorScheme.secondaryContainer,
              textColor: colorScheme.onSecondaryContainer,
              title: "PR 13",
              subtitle: "Dzikir Harian",
              onTap: () {
                Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
              },
            ),
            const SizedBox(width: 12),
            // Kartu 4: Murottal (Surface Container High)
            _buildCompactBentoCard(
              context: context,
              backgroundColor: colorScheme.surfaceContainerHigh,
              textColor: colorScheme.onSurface,
              title: "Murottal",
              subtitle: "Audio qori",
              onTap: () {
                Navigator.push(
                    context, buildScaleFadeRoute(const MurottalPage()));
              },
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Row 3: Sholat Sunnah & Asmaul Husna (Tinggi ~94px)
        Row(
          children: [
            // Kartu 5: Sholat Sunnah (Surface Container High)
            _buildCompactBentoCard(
              context: context,
              backgroundColor: colorScheme.surfaceContainerHigh,
              textColor: colorScheme.onSurface,
              title: "Sholat Sunnah",
              subtitle: "Panduan sholat",
              onTap: () {
                Navigator.push(
                    context, buildScaleFadeRoute(const SholatSunnahPage()));
              },
            ),
            const SizedBox(width: 12),
            // Kartu 6: Asmaul Husna (Tertiary Container)
            _buildCompactBentoCard(
              context: context,
              backgroundColor: colorScheme.tertiaryContainer,
              textColor: colorScheme.onTertiaryContainer,
              title: "Asmaul Husna",
              subtitle: "99 nama Allah",
              height: 94,
              onTap: () {
                Navigator.push(
                    context, buildScaleFadeRoute(const AsmaulHusnaPage()));
              },
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Row 4: Kartu Catatan Kajian (Borderless Editorial, Wajib Login)
        StreamBuilder<int>(
          stream: NotesService().watchNotesCount(),
          builder: (context, snapshot) {
            final noteCount = snapshot.data ?? 0;
            return InkWell(
              onTap: () {
                if (_settings.hapticEnabled) AppHaptics.light();
                if (!AuthGuard.requireLogin(context)) return;
                Navigator.push(
                  context,
                  buildScaleFadeRoute(const NotesListPage()),
                );
              },
              borderRadius: BorderRadius.circular(22),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Catatan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$noteCount catatan',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildPrimaryBentoCard({
    required BuildContext context,
    required Color backgroundColor,
    required Color textColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    const inkBlack = Color(0xFF141614);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_settings.hapticEnabled) AppHaptics.light();
          onTap();
        },
        child: Container(
          height: 135,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textColor.withOpacity(0.70),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Align(
                alignment: Alignment.bottomRight,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: inkBlack,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactBentoCard({
    required BuildContext context,
    required Color backgroundColor,
    required Color textColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    double height = 94,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_settings.hapticEnabled) AppHaptics.light();
          onTap();
        },
        child: Container(
          height: height,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textColor.withOpacity(0.70),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Modal Pilih Kota (Tanpa GPS) ──────────────────────────────────────────

  void _showCityPickerModal(Color sage, Color surface, Color textColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surface,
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
                height: MediaQuery.of(context).size.height * 0.72,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle indicator
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colorScheme.onSurface.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Header Title
                    Text(
                      "Pilih Kota",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Auto Location Card (GPS HP)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _prayerService.isDetectingLocation
                          ? null
                          : () async {
                              if (_settings.hapticEnabled)
                                AppHaptics.selection();
                              void locListener() {
                                if (ctx.mounted) setModalState(() {});
                              }

                              _prayerService.addListener(locListener);
                              setModalState(() {});

                              final success =
                                  await _prayerService.detectDeviceLocation();
                              _prayerService.removeListener(locListener);

                              if (ctx.mounted) {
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
                                    "Gagal mendeteksi lokasi HP, pastikan GPS & izin lokasi aktif",
                                    icon: Icons.location_off_rounded,
                                  );
                                }
                              }
                            },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _prayerService.isAutoLocation
                              ? colorScheme.primary.withValues(alpha: 0.12)
                              : colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Gunakan Lokasi HP (GPS)",
                                    style: TextStyle(
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _prayerService.isAutoLocation
                                        ? "Otomatis: ${_prayerService.selectedCity.name} (${_prayerService.selectedCity.province})"
                                        : "Deteksi otomatis kota & koordinat dari HP",
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (_prayerService.isDetectingLocation)
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              )
                            else if (_prayerService.isAutoLocation)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  "Aktif",
                                  style: TextStyle(
                                    color: colorScheme.onPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  "Aktifkan",
                                  style: TextStyle(
                                    color: colorScheme.onSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Search field
                    Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: colorScheme.onSurfaceVariant,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              onChanged: (val) {
                                setModalState(() {
                                  query = val;
                                });
                              },
                              style: TextStyle(
                                  color: colorScheme.onSurface, fontSize: 13.5),
                              decoration: InputDecoration(
                                hintText: "Cari kota manual...",
                                hintStyle: TextStyle(
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.75),
                                  fontSize: 13.5,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // City List
                    Expanded(
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => Divider(
                          color: colorScheme.outlineVariant
                              .withValues(alpha: 0.25),
                          height: 1,
                        ),
                        itemBuilder: (context, i) {
                          final city = filtered[i];
                          final isSelected = !_prayerService.isAutoLocation &&
                              city.name == _prayerService.selectedCity.name;

                          return InkWell(
                            onTap: () {
                              if (_settings.hapticEnabled)
                                AppHaptics.light();
                              _prayerService.setCity(city);
                              Navigator.pop(ctx);
                              showTopNotification(
                                context,
                                "Kota jadwal sholat: ${city.name}",
                                icon: Icons.location_on_rounded,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          city.name,
                                          style: TextStyle(
                                            color: isSelected
                                                ? colorScheme.primary
                                                : colorScheme.onSurface,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          city.province,
                                          style: TextStyle(
                                            color: colorScheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_rounded,
                                      color: colorScheme.primary,
                                      size: 18,
                                    ),
                                ],
                              ),
                            ),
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

  Widget _historySubCard(String label, String title, String sub, IconData icon,
      Color cardColor, Color textColor, Color sageColor, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        onTap();
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon,
              color: _settings.isDarkMode
                  ? textColor.withOpacity(0.5)
                  : const Color(0xFF5A5F56),
              size: 14),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _settings.isDarkMode
                      ? textColor.withOpacity(0.6)
                      : const Color(0xFF5A5F56))),
        ]),
        const SizedBox(height: 6),
        Text(title,
            style: TextStyle(
                color: textColor, fontSize: 14, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(sub,
            style: TextStyle(
                color: sageColor, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  // ─── Quick Access Section ──────────────────────────────────────────────────

  Widget _buildQuickAccessSection(Color sage, Color surface, Color textColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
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
              "Akses Cepat",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: colorScheme.onSurface,
              ),
            ),
            if (!isGuest && _quickAccess.items.isNotEmpty)
              GestureDetector(
                onTap: () {
                  if (_settings.hapticEnabled) AppHaptics.light();
                  _showEditQuickAccessSheet(sage, surface, textColor);
                },
                child: Text(
                  "Edit",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Content — show populated list if items exist, otherwise guest or empty card
        !isGuest && _quickAccess.items.isNotEmpty
            ? _buildQuickAccessList(sage, surface, textColor)
            : isGuest
                ? _buildQuickAccessGuestCard(sage, surface, textColor)
                : _buildQuickAccessEmptyCard(sage, surface, textColor),
      ],
    );
  }

  Widget _buildQuickAccessGuestCard(
      Color sage, Color surface, Color textColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        Navigator.push(context, buildFadeRoute(const LoginPage()));
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                "Masuk untuk Akses Cepat",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEFECE6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Masuk",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF141614),
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.north_east_rounded,
                    size: 15,
                    color: Color(0xFF141614),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessEmptyCard(
      Color sage, Color surface, Color textColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        _showAddQuickAccessSheet(sage, surface, textColor);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: colorScheme.primary, size: 18),
            const SizedBox(width: 8),
            Text(
              "Tambah Akses Cepat",
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 13,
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
      height: 50,
      child: ListView.separated(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.none,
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
              .slideX(
                  begin: 0.2, end: 0, duration: 300.ms, curve: Curves.easeOut);
        },
      ),
    );
  }

  Widget _buildAddQuickAccessCard(Color sage, Color surface, Color textColor) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        _showAddQuickAccessSheet(sage, surface, textColor);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, color: colorScheme.primary, size: 16),
            const SizedBox(width: 6),
            Text(
              "Tambah",
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.light();
        _navigateQuickAccessItem(item);
      },
      onLongPress: () {
        if (_settings.hapticEnabled) AppHaptics.medium();
        _showRemoveQuickAccessDialog(item, sage, surface, textColor);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(18),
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
                  color: colorScheme.onSurface,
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
        final number =
            int.tryParse(item.data['number']?.toString() ?? '0') ?? 0;
        final name = item.data['name'] ?? item.data['name_latin'] ?? item.title;
        final revelation = item.data['revelation'] ?? '';
        Navigator.push(
          context,
          buildScaleFadeRoute(DetailSurahPage(
            surahNumber: number,
            surahName: name,
            revelation: revelation,
          )),
        );
        break;
      case 'doa':
        Navigator.push(
          context,
          buildScaleFadeRoute(DetailDoaPage(doaData: item.data)),
        );
        break;
      case 'sholat':
        Navigator.push(
          context,
          buildScaleFadeRoute(DetailSholatPage(sholatData: item.data)),
        );
        break;
      case 'asmaul_husna':
        Navigator.push(
          context,
          buildScaleFadeRoute(const AsmaulHusnaPage()),
        );
        break;
      case 'murottal':
        final sNum =
            int.tryParse(item.data['surahNumber']?.toString() ?? '1') ?? 1;
        final sName = (item.data['surahName'] ?? item.title).toString();
        _audioService.playSurah(
            surahNumber: sNum, surahName: sName, initialAyah: 1);
        Navigator.push(context, buildVerticalFadeRoute(const MurottalPlayerView()));
        break;
      case 'pr13':
        Navigator.push(context, buildScaleFadeRoute(const Pr13Page()));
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
          "Hapus dari Akses Cepat?",
          style: TextStyle(
              color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
        ),
        content: Text(
          '"${item.title}" akan dihapus dari Akses Cepat.',
          style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Batal",
                style: TextStyle(color: textColor.withOpacity(0.4))),
          ),
          TextButton(
            onPressed: () {
              _quickAccess.removeItem(item.id);
              Navigator.pop(ctx);
              showTopNotification(context, "Dihapus dari Akses Cepat");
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
          showTopNotification(context, "Ditambahkan ke Akses Cepat");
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
                Text('Masuk untuk melihat riwayat bacaan & dzikir',
                    style: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: () {
              if (_settings.hapticEnabled) AppHaptics.light();
              Navigator.push(context, buildFadeRoute(const LoginPage()));
            },
            style: FilledButton.styleFrom(
              backgroundColor: sage.withOpacity(0.15),
              foregroundColor: sage,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text("Masuk",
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
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textColor)),
            Text("Email: $email", style: TextStyle(color: sage, fontSize: 12)),
            const SizedBox(height: 16),
            TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                    hintText: "Tulis saranmu...",
                    hintStyle: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 13),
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
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textColor)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      "Kamu perlu masuk untuk mengirim saran",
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
                    hintStyle: TextStyle(
                        color: textColor.withOpacity(0.4), fontSize: 13),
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
                  Navigator.push(context, buildFadeRoute(const LoginPage()));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: sage,
                  foregroundColor: onSageColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  "Masuk untuk Kirim Saran",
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
    final cardBg = AppSettings().isDarkMode
        ? const Color(0xFF1A1C19)
        : const Color(0xFFF0F2F0);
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
            "Edit Akses Cepat",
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(item.icon,
                        color: item.accentColor.withOpacity(0.7), size: 18),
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

  static const _categories = [
    'Semua',
    'Surat',
    'Doa',
    'Sholat Sunnah',
    'Asmaul Husna'
  ];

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
    final title =
        (item['title'] ?? '').toString().toLowerCase().replaceAll(' ', '_');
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _filteredItems;
    final sheetHeight = MediaQuery.of(context).size.height * 0.75;

    return SizedBox(
      height: sheetHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header (Title & Close Button)
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Tambah ke Akses Cepat",
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search field
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: colorScheme.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Cari surah, doa...',
                  hintStyle: TextStyle(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                    fontSize: 14,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),
            const SizedBox(height: 12),

            // Category filter chips
            SizedBox(
              height: 36,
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
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: isActive
                            ? colorScheme.primary
                            : colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        cat,
                        style: TextStyle(
                          color: isActive
                              ? colorScheme.onPrimary
                              : colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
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
                            size: 44,
                            color: colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "Tidak ditemukan",
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      padding: const EdgeInsets.only(bottom: 24),
                      separatorBuilder: (_, __) => Divider(
                        thickness: 0.6,
                        height: 1,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                      itemBuilder: (ctx, i) {
                        final item = filtered[i];
                        final itemId = _generateId(item);
                        final isAdded = widget.quickAccess.hasItem(itemId);
                        final type = item['type']?.toString() ?? '';

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 12, horizontal: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['title']?.toString() ?? '',
                                      style: TextStyle(
                                        color: colorScheme.onSurface,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      type,
                                      style: TextStyle(
                                        color: colorScheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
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
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: isAdded
                                        ? colorScheme.primary
                                        : colorScheme.surfaceContainerHighest,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isAdded
                                        ? Icons.check_rounded
                                        : Icons.add_rounded,
                                    color: isAdded
                                        ? colorScheme.onPrimary
                                        : colorScheme.onSurface,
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

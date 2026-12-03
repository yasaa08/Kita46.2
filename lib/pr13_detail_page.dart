import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'services/pr13_progress_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_settings.dart';
import 'main.dart';
import 'quick_access_service.dart';
import 'utils/auth_guard.dart';
import 'streak_service.dart';
import 'theme/app_typography.dart';

class Pr13DetailPage extends StatefulWidget {
  final Map<String, dynamic> doaData;
  final int? initialCount;
  final List<Map<String, dynamic>> pr13List;
  final int currentIndex;

  const Pr13DetailPage({
    super.key,
    required this.doaData,
    this.initialCount,
    this.pr13List = const [],
    this.currentIndex = 0,
  });

  @override
  State<Pr13DetailPage> createState() => _Pr13DetailPageState();
}

class _Pr13DetailPageState extends State<Pr13DetailPage>
    with TickerProviderStateMixin {
  static const String _prefTasbihHeight = 'pr13_tasbih_height';
  static const String _prefTasbihPosition = 'pr13_tasbih_position';
  static const double _minTasbihHeight = 120.0;
  static const double _maxTasbihHeight = 260.0;

  late final List<Map<String, dynamic>> _items;
  late int _currentIndex;
  late final PageController _pageController;

  // Cache lokal per halaman agar swipe antar-PR mulus tanpa berkedip
  final Map<String, int> _cachedCounts = {};
  final Map<String, bool> _cachedCompleted = {};

  int _counter = 0;
  bool _isCompleted = false;

  String _pr9Session = 'pagi';
  late int _targetCount;

  // Preferensi ergonomi tasbih satu tangan
  double _tasbihHeight = 168.0;
  String _tasbihPosition = 'full'; // 'full' | 'left' | 'right'

  Map<String, dynamic> get _currentDoa => _items[_currentIndex];
  int get _prId => (_currentDoa['id'] as int?) ?? 0;
  bool get _isPr9 => _prId == 9;

  late AnimationController _counterPulseCtrl;
  late AnimationController _resetHoldCtrl;
  Timer? _saveTimer;

  final AppSettings _settings = AppSettings();
  final QuickAccessService _quickAccess = QuickAccessService();

  bool _guestNoticeShown = false;
  bool _allowGuestPop = false;

  bool get _isGuest => !AuthGuard.isLoggedIn;

  bool get _hasUnsavedGuestProgress =>
      _isGuest &&
      !_allowGuestPop &&
      (_counter > 0 || _cachedCounts.values.any((c) => c > 0));

  void _showGuestSaveDialog({bool isExiting = false}) {
    if (_settings.hapticEnabled) AppHaptics.light();
    AuthGuard.showLoginPrompt(
      context,
      title: 'Progres Tidak Tersimpan',
      message: isExiting
          ? 'Di mode Tamu, progres dzikir PR 13 tidak tersimpan permanen. Masuk ke akun jika ingin menyimpan progresmu.'
          : 'Kamu sedang dalam mode Tamu, sehingga progres dzikir PR 13 tidak tersimpan ke akun. Masuk sekarang jika ingin menyimpan progresmu.',
      dismissLabel: isExiting ? 'Keluar Tanpa Simpan' : 'Lanjut Tanpa Simpan',
      onDismiss: isExiting
          ? () {
              if (!mounted) return;
              setState(() => _allowGuestPop = true);
              Navigator.pop(context);
            }
          : null,
    );
  }

  int _defaultTargetFor(Map<String, dynamic> doa) {
    final id = (doa['id'] as int?) ?? 0;
    if (id == 9) return 3;
    if (id == 12) return 400;
    return 100;
  }

  String _quickAccessIdFor(Map<String, dynamic> doa) {
    if (doa['id'] != null) return 'pr13_${doa['id']}';
    final title =
        (doa['title'] ?? '').toString().toLowerCase().replaceAll(' ', '_');
    return 'pr13_$title';
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _quickAccess.addListener(_onSettingsChange);

    _items = widget.pr13List.isNotEmpty ? widget.pr13List : [widget.doaData];
    _currentIndex = widget.pr13List.isNotEmpty
        ? widget.currentIndex.clamp(0, _items.length - 1)
        : 0;
    _pageController = PageController(initialPage: _currentIndex);

    _counter = widget.initialCount ?? 0;
    _targetCount = _defaultTargetFor(_currentDoa);
    _isCompleted = _targetCount < 999999 && _counter >= _targetCount;

    final initialTitle = (_currentDoa['title'] ?? '').toString();
    _cachedCounts[initialTitle] = _counter;
    _cachedCompleted[initialTitle] = _isCompleted;

    _counterPulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _resetHoldCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (_settings.hapticEnabled) {
            AppHaptics.medium();
          }
          _resetCounter();
          _resetHoldCtrl.value = 0.0;
        }
      });

    _loadTasbihPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  void _onSettingsChange() => setState(() {});

  Future<void> _loadTasbihPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedHeight = prefs.getDouble(_prefTasbihHeight);
      final savedPosition = prefs.getString(_prefTasbihPosition);
      if (mounted) {
        setState(() {
          if (savedHeight != null) {
            _tasbihHeight =
                savedHeight.clamp(_minTasbihHeight, _maxTasbihHeight);
          }
          if (savedPosition == 'full' ||
              savedPosition == 'left' ||
              savedPosition == 'right') {
            _tasbihPosition = savedPosition!;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveTasbihPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefTasbihHeight, _tasbihHeight);
      await prefs.setString(_prefTasbihPosition, _tasbihPosition);
    } catch (_) {}
  }

  Future<void> _initialize() async {
    if (_isPr9) _determineSession();
    final targetIndex = _currentIndex;
    final id = _prId;
    final title = (_currentDoa['title'] ?? '').toString();

    final counts = await Pr13ProgressService.checkAndApplyAutoReset();
    final effectiveCount = counts[id] ?? 0;
    final target = Pr13ProgressService.targetForId(id);
    final reached = effectiveCount >= target;

    _cachedCounts[title] = effectiveCount;
    _cachedCompleted[title] = reached;
    if (mounted && _currentIndex == targetIndex) {
      setState(() {
        _targetCount = target;
        _counter = effectiveCount;
        _isCompleted = reached;
      });
    }
  }

  void _determineSession() {
    _pr9Session = Pr13ProgressService.pr9SessionType();
    _targetCount = 3;
  }

  void _debouncedSave() {
    _saveTimer?.cancel();
    final doaSnapshot = _currentDoa;
    final countSnapshot = _counter;
    final isPr9Snapshot = _isPr9;
    final targetSnapshot = _targetCount;
    _saveTimer = Timer(const Duration(milliseconds: 1200), () {
      _autoSaveCounterFor(
        doaSnapshot,
        countSnapshot,
        isPr9Snapshot,
        targetSnapshot,
      );
    });
  }

  /// Target bersifat minimal (tanpa batas maksimal) — pengguna tetap bisa tap
  /// melebihi target (misal 101x, 120x, dst.).
  void _incrementCounter() {
    if (AppSettings().hapticEnabled) AppHaptics.medium();
    final title = (_currentDoa['title'] ?? '').toString();
    final bool wasCompleted = _isCompleted;
    final int nextCount = _counter + 1;
    final bool nowCompleted =
        _targetCount < 999999 && nextCount >= _targetCount;

    setState(() {
      _counter = nextCount;
      _isCompleted = nowCompleted;
      _cachedCounts[title] = nextCount;
      _cachedCompleted[title] = nowCompleted;
    });
    _counterPulseCtrl.forward(from: 0.0);

    // Simpan lokal & perbarui ringkasan Beranda/Widget secara instan
    if (_isGuest) {
      Pr13ProgressService.saveCount(
        id: _prId,
        count: nextCount,
        syncFirestore: false,
      );
      if (!_guestNoticeShown) {
        _guestNoticeShown = true;
        showTopNotification(
          context,
          'Mode Tamu: progres tidak tersimpan. Masuk untuk menyimpan.',
          bgColor: Theme.of(context).colorScheme.primary,
          icon: Icons.info_outline_rounded,
        );
      }
    } else {
      Pr13ProgressService.saveCount(
        id: _prId,
        count: nextCount,
        syncFirestore: false,
      );
    }

    if (!wasCompleted && nowCompleted) {
      _onReachTarget();
    } else if (!_isGuest) {
      _debouncedSave();
    }
  }

  void _onReachTarget() {
    if (AppSettings().hapticEnabled) {
      AppHaptics.heavy();
      Future.delayed(const Duration(milliseconds: 200), () {
        AppHaptics.heavy();
      });
    }

    _saveTimer?.cancel();
    if (_isGuest) {
      _showGuestSaveDialog();
      return;
    }

    _saveCompletion();
    StreakService().recordActivity('pr13');

    if (_isPr9) {
      showTopNotification(
        context,
        'Target sesi $_pr9Session terpenuhi!',
        bgColor: Theme.of(context).colorScheme.primary,
      );
    }
  }

  Future<void> _saveCompletion() async {
    await Pr13ProgressService.saveCount(
      id: _prId,
      count: _counter,
      syncFirestore: true,
    );
  }

  Future<void> _autoSaveCounter() async {
    await _autoSaveCounterFor(_currentDoa, _counter, _isPr9, _targetCount);
  }

  Future<void> _autoSaveCounterFor(
    Map<String, dynamic> doa,
    int count,
    bool isPr9,
    int targetCount,
  ) async {
    final id = (doa['id'] as int?) ??
        Pr13ProgressService.parseIdFromTitle((doa['title'] ?? '').toString()) ??
        0;
    if (id <= 0) return;
    await Pr13ProgressService.saveCount(
      id: id,
      count: count,
      syncFirestore: true,
    );
  }

  void _resetCounter() {
    if (_isPr9) {
      _determineSession();
    }
    final title = (_currentDoa['title'] ?? '').toString();
    setState(() {
      _counter = 0;
      _isCompleted = false;
      _cachedCounts[title] = 0;
      _cachedCompleted[title] = false;
    });

    _saveTimer?.cancel();
    Pr13ProgressService.saveCount(
      id: _prId,
      count: 0,
      syncFirestore: true,
    );
    showTopNotification(context, 'Hitungan direset!');
  }

  void _onPageChanged(int newIndex) {
    // Simpan progres PR sebelumnya sebelum pindah
    _saveTimer?.cancel();
    _autoSaveCounterFor(_currentDoa, _counter, _isPr9, _targetCount);

    final nextDoa = _items[newIndex];
    final nextTitle = (nextDoa['title'] ?? '').toString();
    final nextTarget = _defaultTargetFor(nextDoa);
    final cachedCount = _cachedCounts[nextTitle] ?? 0;

    setState(() {
      _currentIndex = newIndex;
      _targetCount = nextTarget;
      _counter = cachedCount;
      _isCompleted = _cachedCompleted[nextTitle] ??
          (nextTarget < 999999 && cachedCount >= nextTarget);
    });

    _initialize();
  }

  Future<void> _toggleQuickAccess(ColorScheme colorScheme) async {
    if (!AuthGuard.requireLogin(context)) return;
    final doa = _currentDoa;
    final title = (doa['title'] ?? 'PR 13').toString();
    final id = _quickAccessIdFor(doa);
    final added = await _quickAccess.toggleItem(
      QuickAccessItem(
        id: id,
        title: title,
        type: 'pr13',
        data: doa,
      ),
    );
    if (_settings.hapticEnabled) AppHaptics.light();
    if (!mounted) return;
    showTopNotification(
      context,
      added
          ? '$title disematkan di Akses Cepat'
          : '$title dihapus dari Akses Cepat',
      bgColor: colorScheme.primary,
      icon: added ? Icons.star_rounded : Icons.star_border_rounded,
    );
  }

  void _showTasbihSettingsSheet() {
    if (_settings.hapticEnabled) AppHaptics.light();
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;

            Widget buildPill({
              required String label,
              required bool selected,
              required VoidCallback onTap,
            }) {
              return Expanded(
                child: Material(
                  color: selected ? cs.primary : cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Center(
                        child: Text(
                          label,
                          style: AppTypography.label(
                            size: 13,
                            weight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? cs.onPrimary
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final isCompact = _tasbihHeight <= 150;
            final isMedium = _tasbihHeight > 150 && _tasbihHeight < 215;
            final isTall = _tasbihHeight >= 215;

            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: cs.onSurfaceVariant.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Atur Tasbih',
                      style: AppTypography.title(
                        size: 17,
                        weight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Posisi',
                      style: AppTypography.label(
                        size: 12,
                        weight: FontWeight.w600,
                        color: cs.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        buildPill(
                          label: 'Penuh',
                          selected: _tasbihPosition == 'full',
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihPosition = 'full');
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                        const SizedBox(width: 8),
                        buildPill(
                          label: 'Kiri',
                          selected: _tasbihPosition == 'left',
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihPosition = 'left');
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                        const SizedBox(width: 8),
                        buildPill(
                          label: 'Kanan',
                          selected: _tasbihPosition == 'right',
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihPosition = 'right');
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tinggi',
                      style: AppTypography.label(
                        size: 12,
                        weight: FontWeight.w600,
                        color: cs.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        buildPill(
                          label: 'Ringkas',
                          selected: isCompact,
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihHeight = 130.0);
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                        const SizedBox(width: 8),
                        buildPill(
                          label: 'Sedang',
                          selected: isMedium,
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihHeight = 180.0);
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                        const SizedBox(width: 8),
                        buildPill(
                          label: 'Tinggi',
                          selected: isTall,
                          onTap: () {
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() => _tasbihHeight = 240.0);
                            setSheetState(() {});
                            _saveTasbihPrefs();
                          },
                        ),
                      ],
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

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onSettingsChange);
    _saveTimer?.cancel();
    _autoSaveCounter();
    _pageController.dispose();
    _counterPulseCtrl.dispose();
    _resetHoldCtrl.dispose();
    super.dispose();
  }

  Widget _buildReadingContent(
    BuildContext context,
    int pageIndex,
    ColorScheme colorScheme,
    double bottomContentPadding,
  ) {
    final doa = _items[pageIndex];
    final int prNumber = (doa['id'] as int?) ?? (pageIndex + 1);
    final int pageTarget = _defaultTargetFor(doa);
    final String arabic = (doa['arabic'] ?? '').toString();
    final String latin = (doa['latin'] ?? '').toString();
    final String translation = (doa['translation'] ?? '').toString();
    final String notes = (doa['notes'] ?? '').toString().trim();

    final double arabicSize = _settings.arabicFontSize.clamp(28.0, 32.0);
    final String targetBadge = 'TARGET ${pageTarget}X';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 12, 24, bottomContentPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Judul utama bersih & konsisten
          Text(
            'Pengamalan Rutin $prNumber',
            textAlign: TextAlign.left,
            style: AppTypography.headline(
              size: 22,
              weight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.25,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),

          // Label target kecil aksen tema
          Text(
            targetBadge,
            textAlign: TextAlign.left,
            style: AppTypography.label(
              size: 11,
              weight: FontWeight.w700,
              letterSpacing: 0.9,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 24),

          if (arabic.isNotEmpty) ...[
            Text(
              arabic,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: _settings.getArabicStyle(
                fontSize: arabicSize,
                color: colorScheme.onSurface,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (latin.isNotEmpty) ...[
            Text(
              latin,
              style: AppTypography.body(
                size: 14,
                weight: FontWeight.w500,
                color: colorScheme.primary,
                height: 1.6,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 14),
          ],
          if (translation.isNotEmpty) ...[
            Text(
              translation,
              style: AppTypography.body(
                size: 15,
                weight: FontWeight.w400,
                color: colorScheme.onSurface.withValues(alpha: 0.88),
                height: 1.6,
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 28),
            Divider(
              height: 1,
              thickness: 0.6,
              color: colorScheme.outlineVariant.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 14),
            Text(
              notes,
              style: AppTypography.body(
                size: 13,
                weight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _onResetHoldStart() {
    if (_settings.hapticEnabled) AppHaptics.selection();
    _resetHoldCtrl.forward();
  }

  void _onResetHoldCancel() {
    if (_resetHoldCtrl.status != AnimationStatus.completed &&
        (_resetHoldCtrl.isAnimating || _resetHoldCtrl.value > 0)) {
      _resetHoldCtrl.reverse();
    }
  }

  Widget _buildHoldToResetButton(ColorScheme colorScheme) {
    return Tooltip(
      message: 'Tahan untuk reset',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _onResetHoldStart(),
        onPointerUp: (_) => _onResetHoldCancel(),
        onPointerCancel: (_) => _onResetHoldCancel(),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: AnimatedBuilder(
            animation: _resetHoldCtrl,
            builder: (context, child) {
              final v = _resetHoldCtrl.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(
                      value: v,
                      strokeWidth: 2.4,
                      backgroundColor: v > 0
                          ? colorScheme.onSurfaceVariant.withValues(alpha: 0.14)
                          : Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        colorScheme.primary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.refresh_rounded,
                    size: 19,
                    color: v > 0
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTasbihPanel(
    BuildContext context,
    ColorScheme colorScheme,
    double bottomSafeArea,
  ) {
    final bool isFull = _tasbihPosition == 'full';
    final bool isRight = _tasbihPosition == 'right';
    final double screenWidth = MediaQuery.of(context).size.width;
    final double panelWidth = isFull ? screenWidth : screenWidth * 0.68;

    final bool hasFiniteTarget = _targetCount < 999999;
    final bool reachedTarget = hasFiniteTarget && _counter >= _targetCount;
    final double progress = !hasFiniteTarget
        ? 0.0
        : (_counter / _targetCount).clamp(0.0, 1.0);

    final Color panelBg = reachedTarget
        ? Color.alphaBlend(
            colorScheme.primary.withValues(alpha: 0.14),
            colorScheme.surfaceContainerHigh,
          )
        : colorScheme.surfaceContainerHigh;

    final BorderRadius panelRadius = isFull
        ? const BorderRadius.vertical(top: Radius.circular(28))
        : BorderRadius.circular(32);

    String caption;
    if (_isPr9 && _pr9Session == 'malam') {
      caption = 'Malam (tanpa batas) • Ketuk untuk menghitung';
    } else if (reachedTarget) {
      caption = 'Target terpenuhi • Ketuk untuk lanjut';
    } else if (_isPr9) {
      caption = 'Target $_targetCount ($_pr9Session) • Ketuk untuk menghitung';
    } else {
      caption = 'Target $_targetCount • Ketuk untuk menghitung';
    }

    final double countFontSize = _tasbihHeight < 150 ? 44.0 : 48.0;

    final Widget panelContent = Container(
      width: panelWidth,
      height: _tasbihHeight + (isFull ? bottomSafeArea : 0),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: panelRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withValues(alpha: _settings.isDarkMode ? 0.30 : 0.10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: panelRadius,
        child: Column(
          children: [
            // Progress bar tipis di tepi atas panel
            if (hasFiniteTarget)
              LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor:
                    colorScheme.outlineVariant.withValues(alpha: 0.2),
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),

            // Drag handle pill untuk mengubah tinggi panel secara bebas
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) {
                setState(() {
                  _tasbihHeight = (_tasbihHeight - details.delta.dy)
                      .clamp(_minTasbihHeight, _maxTasbihHeight);
                });
              },
              onVerticalDragEnd: (_) {
                if (_settings.hapticEnabled) AppHaptics.selection();
                _saveTasbihPrefs();
              },
              child: SizedBox(
                width: double.infinity,
                height: 22,
                child: Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),

            // Area Tap Tasbih (selalu aktif) + tombol Hold-to-Reset & Pengaturan di sudut atas panel
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _incrementCounter,
                        splashColor:
                            colorScheme.primary.withValues(alpha: 0.14),
                        highlightColor:
                            colorScheme.primary.withValues(alpha: 0.06),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            48,
                            0,
                            48,
                            isFull ? bottomSafeArea + 8 : 10,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ScaleTransition(
                                  scale: Tween<double>(begin: 1.0, end: 1.08)
                                      .animate(
                                    CurvedAnimation(
                                      parent: _counterPulseCtrl,
                                      curve: Curves.easeOut,
                                    ),
                                  ),
                                  child: Text(
                                    '$_counter',
                                    style: AppTypography.headline(
                                      size: countFontSize,
                                      weight: FontWeight.w800,
                                      letterSpacing: -1.0,
                                      height: 1.05,
                                      color: reachedTarget
                                          ? colorScheme.primary
                                          : colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  caption,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.body(
                                    size: 12,
                                    weight: reachedTarget
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: reachedTarget
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Pojok kiri atas panel: Hold to Reset (~1 detik)
                  Positioned(
                    top: 0,
                    left: 8,
                    child: _buildHoldToResetButton(colorScheme),
                  ),

                  // Pojok kanan atas panel: Pengaturan Tasbih
                  Positioned(
                    top: 0,
                    right: 8,
                    child: IconButton(
                      icon: Icon(
                        Icons.tune_rounded,
                        size: 19,
                        color: colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.72),
                      ),
                      tooltip: 'Atur Tasbih',
                      onPressed: _showTasbihSettingsSheet,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (isFull) {
      return Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: panelContent,
      );
    }

    return Positioned(
      left: isRight ? null : 16,
      right: isRight ? 16 : null,
      bottom: 16 + bottomSafeArea,
      child: panelContent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final double bottomSafeArea = MediaQuery.of(context).padding.bottom;

    final bool hasMultiple = _items.length > 1;
    final bool isPinned = _quickAccess.hasItem(_quickAccessIdFor(_currentDoa));

    final double bottomContentPadding =
        _tasbihHeight + bottomSafeArea + (_tasbihPosition == 'full' ? 36 : 52);

    return PopScope(
      canPop: !_hasUnsavedGuestProgress,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _saveTimer?.cancel();
          _autoSaveCounter();
        } else if (_hasUnsavedGuestProgress) {
          _showGuestSaveDialog(isExiting: true);
        }
      },
      child: Scaffold(
        backgroundColor: scaffoldBg,
        appBar: AppBar(
          centerTitle: true,
          title: hasMultiple
              ? Text(
                  '${_currentIndex + 1} / ${_items.length}',
                  style: AppTypography.label(
                    size: 14,
                    weight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          backgroundColor: scaffoldBg,
          foregroundColor: colorScheme.onSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          actions: [
            IconButton(
              icon: Icon(
                isPinned ? Icons.star_rounded : Icons.star_border_rounded,
                size: 22,
                color:
                    isPinned ? colorScheme.primary : colorScheme.onSurfaceVariant,
              ),
              tooltip: isPinned
                  ? 'Hapus dari Akses Cepat'
                  : 'Sematkan ke Akses Cepat',
              onPressed: () => _toggleQuickAccess(colorScheme),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: _items.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) => _buildReadingContent(
                context,
                index,
                colorScheme,
                bottomContentPadding,
              ),
            ),
            _buildTasbihPanel(context, colorScheme, bottomSafeArea),
          ],
        ),
      ),
    );
  }
}

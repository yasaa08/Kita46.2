import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'quick_access_service.dart';
import 'utils/auth_guard.dart';
import 'streak_service.dart';
import 'theme/app_typography.dart';
import 'widgets/top_notification.dart';
import 'widgets/version_selector.dart';

class DetailDoaPage extends StatefulWidget {
  final Map<String, dynamic> doaData;
  final List<Map<String, dynamic>> doaList;
  final int currentIndex;

  const DetailDoaPage({
    super.key,
    required this.doaData,
    this.doaList = const [],
    this.currentIndex = 0,
  });

  @override
  State<DetailDoaPage> createState() => _DetailDoaPageState();
}

class _DetailDoaPageState extends State<DetailDoaPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _floatingBarController;
  final ValueNotifier<bool> _floatingBarVisible = ValueNotifier(true);
  double _lastScrollOffset = 0;

  final AppSettings _settings = AppSettings();
  final QuickAccessService _quickAccess = QuickAccessService();

  late final List<Map<String, dynamic>> _items;
  late int _currentIndex;
  late final PageController _pageController;
  final Map<int, int> _versionIndexByPage = {};

  Map<String, dynamic> get _currentDoa => _items[_currentIndex];

  String _quickAccessIdFor(Map<String, dynamic> doa) {
    if (doa['id'] != null) {
      return 'doa_${doa['id']}';
    }
    final title =
        (doa['title'] ?? '').toString().toLowerCase().replaceAll(' ', '_');
    return 'doa_$title';
  }

  String _formatSource(String rawNotes) {
    final trimmed = rawNotes.trim();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^(Sumber|Riwayat|Catatan)\s*:', caseSensitive: false)
        .hasMatch(trimmed)) {
      return trimmed;
    }
    return 'Sumber: $trimmed';
  }

  void _goToPage(int index) {
    if (index < 0 || index >= _items.length) return;
    if (_settings.hapticEnabled) AppHaptics.light();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _copyCurrentDoa(ColorScheme colorScheme) async {
    final doa = _currentDoa;
    final title = (doa['title'] ?? 'Doa').toString();
    final arabicVersions =
        extractTextVersions((doa['arabic'] ?? '').toString());
    final latinVersions = extractTextVersions((doa['latin'] ?? '').toString());
    final translationVersions =
        extractTextVersions((doa['translation'] ?? '').toString());
    final notesVersions = extractTextVersions((doa['notes'] ?? '').toString());

    final versionIndex = _versionIndexByPage[_currentIndex] ?? 0;
    final arabic = resolveVersionText(arabicVersions, versionIndex);
    final latin = resolveVersionText(latinVersions, versionIndex);
    final translation = resolveVersionText(translationVersions, versionIndex);
    final notes = _formatSource(
      resolveVersionText(
        notesVersions,
        versionIndex,
        fallbackToFirstWhenSingle: true,
      ),
    );

    final buffer = StringBuffer(title);
    if (arabic.isNotEmpty) buffer.write('\n\n$arabic');
    if (latin.isNotEmpty) buffer.write('\n\n$latin');
    if (translation.isNotEmpty) buffer.write('\n\n"$translation"');
    if (notes.isNotEmpty) buffer.write('\n\n$notes');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (_settings.hapticEnabled) AppHaptics.light();
    if (!mounted) return;
    showTopNotification(
      context,
      'Doa disalin',
      bgColor: colorScheme.primary,
      icon: Icons.copy_rounded,
    );
  }

  Future<void> _togglePinCurrentDoa(ColorScheme colorScheme) async {
    if (!AuthGuard.requireLogin(context)) return;
    final doa = _currentDoa;
    final title = (doa['title'] ?? 'Doa').toString();
    final id = _quickAccessIdFor(doa);
    final added = await _quickAccess.toggleItem(
      QuickAccessItem(
        id: id,
        title: title,
        type: 'doa',
        data: doa,
      ),
    );
    if (_settings.hapticEnabled) AppHaptics.light();
    if (!mounted) return;
    showTopNotification(
      context,
      added ? 'Doa disematkan di Akses Cepat' : 'Doa dihapus dari Akses Cepat',
      bgColor: colorScheme.primary,
      icon: added ? Icons.star_rounded : Icons.star_border_rounded,
    );
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _quickAccess.addListener(_onSettingsChange);
    StreakService().recordActivity('doa');

    _items = widget.doaList.isNotEmpty ? widget.doaList : [widget.doaData];
    _currentIndex = widget.doaList.isNotEmpty
        ? widget.currentIndex.clamp(0, _items.length - 1)
        : 0;
    _pageController = PageController(initialPage: _currentIndex);

    _floatingBarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onSettingsChange);
    _pageController.dispose();
    _floatingBarVisible.dispose();
    _floatingBarController.dispose();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  bool _onVerticalScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollUpdateNotification) {
      final offset = notification.metrics.pixels;
      final delta = offset - _lastScrollOffset;
      _lastScrollOffset = offset;
      if (delta > 8 && offset > 40 && _floatingBarVisible.value) {
        _floatingBarVisible.value = false;
        _floatingBarController.reverse();
      } else if ((delta < -8 || offset <= 24) && !_floatingBarVisible.value) {
        _floatingBarVisible.value = true;
        _floatingBarController.forward();
      }
    }
    return false;
  }

  Widget _buildDoaContent(
    BuildContext context,
    int pageIndex,
    ColorScheme colorScheme,
  ) {
    final doa = _items[pageIndex];
    final arabicVersions =
        extractTextVersions((doa['arabic'] ?? '').toString());
    final latinVersions = extractTextVersions((doa['latin'] ?? '').toString());
    final translationVersions =
        extractTextVersions((doa['translation'] ?? '').toString());
    final notesVersions = extractTextVersions((doa['notes'] ?? '').toString());

    int maxVersionCount = [
      arabicVersions.length,
      latinVersions.length,
      translationVersions.length,
      notesVersions.length,
    ].fold(0, (a, b) => a > b ? a : b);
    if (maxVersionCount == 0) maxVersionCount = 1;

    final currentVersionIndex =
        (_versionIndexByPage[pageIndex] ?? 0).clamp(0, maxVersionCount - 1);

    final String arabic =
        resolveVersionText(arabicVersions, currentVersionIndex);
    final String latin = resolveVersionText(latinVersions, currentVersionIndex);
    final String translation =
        resolveVersionText(translationVersions, currentVersionIndex);
    final String rawNotes = resolveVersionText(
      notesVersions,
      currentVersionIndex,
      fallbackToFirstWhenSingle: true,
    );
    final String formattedSource = _formatSource(rawNotes);

    final String title = (doa['title'] ?? 'Detail Doa').toString();
    final String category = (doa['category'] ?? '').toString().trim();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        _items.length > 1 ? 120 : 40,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Label Kategori Kecil (Uppercase Muted)
          if (category.isNotEmpty) ...[
            Text(
              category.toUpperCase(),
              textAlign: TextAlign.left,
              style: AppTypography.label(
                size: 11,
                weight: FontWeight.w600,
                letterSpacing: 0.9,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 6),
          ],

          // Judul Doa Lengkap (Editorial Typography-First, Tanpa maxLines)
          Text(
            title,
            textAlign: TextAlign.left,
            style: AppTypography.headline(
              size: 22,
              weight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.25,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 24),

          VersionDropdownPill(
            maxVersionCount: maxVersionCount,
            currentVersionIndex: currentVersionIndex,
            hapticEnabled: _settings.hapticEnabled,
            onChanged: (v) => setState(() => _versionIndexByPage[pageIndex] = v),
          ),

          // Teks Arab (Font LPMQ Standar Kemenag secara default)
          if (arabic.isNotEmpty) ...[
            Text(
              arabic,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: _settings.getArabicStyle(
                fontSize: _settings.arabicFontSize + 4,
                color: colorScheme.onSurface,
                height: 2.05,
              ),
            ),
            const SizedBox(height: 28),
          ],

          // Transliterasi Latin
          if (latin.isNotEmpty) ...[
            Text(
              latin,
              style: AppTypography.body(
                size: 15.5,
                weight: FontWeight.w500,
                color: colorScheme.onSurface.withValues(alpha: 0.92),
                height: 1.65,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Terjemahan
          if (translation.isNotEmpty) ...[
            Text(
              translation,
              style: AppTypography.body(
                size: 14.5,
                weight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant,
                height: 1.65,
              ),
            ),
          ],

          // Sumber / Keterangan Minimalis (Garis tipis + teks tenang)
          if (formattedSource.isNotEmpty) ...[
            const SizedBox(height: 28),
            Divider(
              height: 1,
              thickness: 0.6,
              color: colorScheme.outlineVariant.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 14),
            Text(
              formattedSource,
              style: AppTypography.body(
                size: 12,
                weight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
                height: 1.55,
              ),
            ),
          ],

          // Tombol Salin minimalis di bagian paling bawah konten
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _copyCurrentDoa(colorScheme),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Salin',
                      style: AppTypography.label(
                        size: 13,
                        weight: FontWeight.w500,
                        color:
                            colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    final bool isPinned = _quickAccess.hasItem(_quickAccessIdFor(_currentDoa));
    final bool hasMultiple = _items.length > 1;
    final bool hasPrev = _currentIndex > 0;
    final bool hasNext = _currentIndex < _items.length - 1;

    return Scaffold(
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
            tooltip: isPinned
                ? 'Hapus dari Akses Cepat'
                : 'Sematkan ke Akses Cepat',
            icon: Icon(
              isPinned ? Icons.star_rounded : Icons.star_border_rounded,
              size: 22,
              color:
                  isPinned ? colorScheme.primary : colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _togglePinCurrentDoa(colorScheme),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onVerticalScroll,
            child: PageView.builder(
              controller: _pageController,
              itemCount: _items.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
                _lastScrollOffset = 0;
                if (!_floatingBarVisible.value) {
                  _floatingBarVisible.value = true;
                  _floatingBarController.forward();
                }
              },
              itemBuilder: (context, index) =>
                  _buildDoaContent(context, index, colorScheme),
            ),
          ),

          // Kapsul Navigasi Bawah Minimalis (<  1 / 54  >)
          if (hasMultiple)
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _floatingBarVisible,
                  builder: (context, isVisible, child) {
                    return AnimatedBuilder(
                      animation: _floatingBarController,
                      builder: (_, child) {
                        final curved = Curves.easeOutCubic
                            .transform(_floatingBarController.value);
                        return IgnorePointer(
                          ignoring: _floatingBarController.value < 0.1,
                          child: Transform.translate(
                            offset: Offset(0, 72 * (1 - curved)),
                            child: Opacity(
                              opacity: curved.clamp(0.0, 1.0),
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 6),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: _settings.isDarkMode ? 0.28 : 0.10,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _NavBtn(
                              icon: Icons.chevron_left_rounded,
                              enabled: hasPrev,
                              onTap: () => _goToPage(_currentIndex - 1),
                              colorScheme: colorScheme,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Text(
                                '${_currentIndex + 1} / ${_items.length}',
                                style: AppTypography.title(
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                            _NavBtn(
                              icon: Icons.chevron_right_rounded,
                              enabled: hasNext,
                              onTap: () => _goToPage(_currentIndex + 1),
                              colorScheme: colorScheme,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavBtn extends StatefulWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final ColorScheme colorScheme;

  const _NavBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
    required this.colorScheme,
  });

  @override
  State<_NavBtn> createState() => _NavBtnState();
}

class _NavBtnState extends State<_NavBtn> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.colorScheme.primary;
    final disabledColor =
        widget.colorScheme.onSurfaceVariant.withValues(alpha: 0.3);

    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.enabled
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap();
            }
          : null,
      onTapCancel:
          widget.enabled ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: widget.enabled
                ? activeColor.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Icon(
            widget.icon,
            color: widget.enabled ? activeColor : disabledColor,
            size: 22,
          ),
        ),
      ),
    );
  }
}

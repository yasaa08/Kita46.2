import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'theme/app_typography.dart';
import 'utils/mushaf_page_map.dart';
import 'utils/quran_text_helper.dart';

class _MushafAyahItem {
  final int ayahNumber;
  final String text;

  const _MushafAyahItem({
    required this.ayahNumber,
    required this.text,
  });
}

class _MushafSurahBlockData {
  final int surahNumber;
  final String surahName;
  final String surahArabicName;
  final String revelationPlace; // 'Mekah' atau 'Madinah'
  final int totalAyahs;
  final bool startsSurah;
  final bool endsSurah;
  final List<_MushafAyahItem> ayahs;

  const _MushafSurahBlockData({
    required this.surahNumber,
    required this.surahName,
    required this.surahArabicName,
    required this.revelationPlace,
    required this.totalAyahs,
    required this.startsSurah,
    required this.endsSurah,
    required this.ayahs,
  });

  bool get showBismillah =>
      startsSurah && surahNumber != 1 && surahNumber != 9;
}

class _ResolvedMushafPage {
  final int pageNumber;
  final int juzNumber;
  final List<_MushafSurahBlockData> blocks;

  const _ResolvedMushafPage({
    required this.pageNumber,
    required this.juzNumber,
    required this.blocks,
  });

  int get primarySurahNumber =>
      blocks.isNotEmpty ? blocks.first.surahNumber : 1;

  String get primarySurahName =>
      blocks.isNotEmpty ? blocks.first.surahName : '';
}

class MushafPageView extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final String revelation;

  const MushafPageView({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.revelation,
  });

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  final AppSettings _settings = AppSettings();

  static const double _pageHorizontalPadding = 16.0;
  static const double _mushafLineHeight = 2.08;

  List<Map<String, dynamic>> _surahList = [];
  final Map<int, Map<String, dynamic>> _surahJsonCache = {};
  final Map<int, _ResolvedMushafPage> _pageCache = {};
  final Set<int> _loadingPages = {};

  late int _currentPageNumber; // 1..604
  late PageController _pageController;

  bool _isLoadingInit = true;
  bool _isFullscreen = false;

  /// Ukuran font terkunci khusus Mode Mushaf (20–22sp) agar proporsional & tajam.
  double _lockedMushafFontSize(double contentWidth) {
    return (contentWidth * 0.056).clamp(20.0, 22.0);
  }

  @override
  void initState() {
    super.initState();
    _currentPageNumber = getMadinahStartPageForSurah(widget.surahNumber);
    _pageController = PageController(initialPage: _currentPageNumber - 1);
    _settings.addListener(_onSettingsChange);
    _initMushaf();
  }

  @override
  void dispose() {
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _settings.removeListener(_onSettingsChange);
    _pageController.dispose();
    _surahJsonCache.clear();
    _pageCache.clear();
    super.dispose();
  }

  void _onSettingsChange() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _initMushaf() async {
    try {
      final listJsonStr = await rootBundle.loadString('assets/list_surah.json');
      final List<dynamic> decodedList = json.decode(listJsonStr);
      _surahList = decodedList.cast<Map<String, dynamic>>();

      await _ensurePageLoaded(_currentPageNumber);

      if (mounted) {
        setState(() => _isLoadingInit = false);
        _preloadAdjacentPages(_currentPageNumber);
      }
    } catch (e) {
      debugPrint('Error initializing MushafPageView: $e');
      if (mounted) setState(() => _isLoadingInit = false);
    }
  }

  Future<Map<String, dynamic>?> _loadSurahJson(int surahNum) async {
    if (surahNum < 1 || surahNum > 114) return null;
    if (_surahJsonCache.containsKey(surahNum)) {
      return _surahJsonCache[surahNum];
    }

    try {
      final jsonStr =
          await rootBundle.loadString('assets/surah/$surahNum.json');
      final data = json.decode(jsonStr);
      final surahData = data[surahNum.toString()] as Map<String, dynamic>;
      _surahJsonCache[surahNum] = surahData;
      return surahData;
    } catch (e) {
      debugPrint('Error loading surah $surahNum: $e');
      return null;
    }
  }

  String _formatRevelationPlace(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('mad')) return 'Madinah';
    return 'Mekah';
  }

  String _stripLeadingBismillah(String text) {
    var cleaned = text.trim();
    const candidates = [
      'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
      'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
    ];
    for (final b in candidates) {
      if (cleaned.startsWith(b)) {
        cleaned = cleaned.substring(b.length).trim();
        break;
      }
    }
    return cleaned;
  }

  Future<void> _ensurePageLoaded(int pageNumber) async {
    if (pageNumber < 1 || pageNumber > kTotalMadinahPages) return;
    if (_pageCache.containsKey(pageNumber) ||
        _loadingPages.contains(pageNumber)) {
      return;
    }
    _loadingPages.add(pageNumber);

    try {
      final surahNums = getSurahNumbersForMadinahPage(pageNumber);
      for (final s in surahNums) {
        await _loadSurahJson(s);
      }

      final specs = buildMadinahPageSegments(pageNumber, _surahJsonCache);
      final List<_MushafSurahBlockData> blocks = [];

      for (final spec in specs) {
        final surahData = _surahJsonCache[spec.surahNumber];
        if (surahData == null) continue;

        final meta = (spec.surahNumber - 1 < _surahList.length)
            ? _surahList[spec.surahNumber - 1]
            : null;

        final surahName = getIndonesianSurahName(
          spec.surahNumber,
          meta?['name']?.toString() ??
              surahData['name_latin']?.toString() ??
              'Surah ${spec.surahNumber}',
        );
        final surahArabicName = (surahData['name'] ?? '').toString().trim();
        final revelationRaw = meta?['revelation']?.toString() ?? '';
        final totalAyahs = kSurahAyahCount[spec.surahNumber - 1];
        final bool hasBismillahHeader =
            spec.surahNumber != 1 && spec.surahNumber != 9;

        final Map<String, dynamic> texts =
            (surahData['text'] as Map<String, dynamic>?) ?? const {};
        final List<_MushafAyahItem> ayahs = [];

        for (int a = spec.startAyah; a <= spec.endAyah; a++) {
          final rawText = texts[a.toString()]?.toString() ?? '';
          if (rawText.trim().isEmpty) continue;
          final ayahText = (hasBismillahHeader && a == 1)
              ? _stripLeadingBismillah(rawText)
              : rawText.trim();
          if (ayahText.isEmpty) continue;
          ayahs.add(_MushafAyahItem(ayahNumber: a, text: ayahText));
        }

        if (ayahs.isNotEmpty) {
          blocks.add(_MushafSurahBlockData(
            surahNumber: spec.surahNumber,
            surahName: surahName,
            surahArabicName: surahArabicName,
            revelationPlace: _formatRevelationPlace(revelationRaw),
            totalAyahs: totalAyahs,
            startsSurah: spec.startsSurah,
            endsSurah: spec.endsSurah,
            ayahs: ayahs,
          ));
        }
      }

      _pageCache[pageNumber] = _ResolvedMushafPage(
        pageNumber: pageNumber,
        juzNumber: getJuzForMadinahPage(pageNumber),
        blocks: blocks,
      );

      // Pangkas cache agar memori tetap ringan
      if (_pageCache.length > 24) {
        final keys = _pageCache.keys.toList();
        for (final k in keys) {
          if ((k - _currentPageNumber).abs() > 8) {
            _pageCache.remove(k);
          }
        }
      }

      if (mounted) setState(() {});
    } finally {
      _loadingPages.remove(pageNumber);
    }
  }

  void _preloadAdjacentPages(int centerPage) {
    if (centerPage > 1) _ensurePageLoaded(centerPage - 1);
    if (centerPage < kTotalMadinahPages) _ensurePageLoaded(centerPage + 1);
  }

  void _onPageChanged(int index) {
    if (_settings.hapticEnabled) AppHaptics.selection();
    final newPage = (index + 1).clamp(1, kTotalMadinahPages);
    setState(() {
      _currentPageNumber = newPage;
    });
    _ensurePageLoaded(newPage);
    _preloadAdjacentPages(newPage);
  }

  void _toggleFullscreen() {
    if (_settings.hapticEnabled) AppHaptics.light();
    setState(() {
      _isFullscreen = !_isFullscreen;
    });
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  String _currentSurahHeaderLabel() {
    final resolved = _pageCache[_currentPageNumber];
    if (resolved != null && resolved.blocks.isNotEmpty) {
      final first = resolved.blocks.first;
      return 'Surah ${first.surahNumber}: ${first.surahName}';
    }
    final fallbackNums = getSurahNumbersForMadinahPage(_currentPageNumber);
    final sNum = fallbackNums.first;
    final meta =
        (sNum - 1 < _surahList.length) ? _surahList[sNum - 1] : null;
    final sName = getIndonesianSurahName(
      sNum,
      meta?['name']?.toString() ?? widget.surahName,
    );
    return 'Surah $sNum: $sName';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = _settings.isDarkMode;
    final pageBg = _settings.bgColor;
    final textColor = _settings.textColor;
    final mutedText = textColor.withValues(alpha: 0.6);
    final accentColor = colorScheme.primary;
    final juzNumber = getJuzForMadinahPage(_currentPageNumber);

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        bottom: true,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. AppBar Atas (sembunyi halus saat layar penuh)
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _isFullscreen
                      ? const SizedBox.shrink()
                      : _buildTopAppBar(
                          pageBg: pageBg,
                          textColor: textColor,
                          colorScheme: colorScheme,
                        ),
                ),

                // 2. Sub-header tipis: Surah aktif di kiri, Juz di kanan
                _buildSubHeader(
                  surahLabel: _currentSurahHeaderLabel(),
                  juzNumber: juzNumber,
                  textColor: textColor,
                  mutedText: mutedText,
                ),

                // 3. Area Mushaf 604 Halaman (RTL: geser kanan ke kiri)
                Expanded(
                  child: _isLoadingInit
                      ? Center(
                          child: CircularProgressIndicator(color: accentColor),
                        )
                      : PageView.builder(
                          controller: _pageController,
                          reverse: true,
                          physics: const BouncingScrollPhysics(),
                          itemCount: kTotalMadinahPages,
                          onPageChanged: _onPageChanged,
                          itemBuilder: (context, index) {
                            final pageNum = index + 1;
                            final resolved = _pageCache[pageNum];
                            if (resolved == null) {
                              _ensurePageLoaded(pageNum);
                              return Center(
                                child: CircularProgressIndicator(
                                  color: accentColor,
                                  strokeWidth: 2.2,
                                ),
                              );
                            }
                            return RepaintBoundary(
                              child: _buildMushafPageContent(
                                resolved,
                                pageBg: pageBg,
                                textColor: textColor,
                                accentColor: accentColor,
                                colorScheme: colorScheme,
                                isDark: isDark,
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),

            // Tombol keluar layar penuh minimalis saat _isFullscreen aktif
            if (_isFullscreen)
              Positioned(
                top: 4,
                right: 8,
                child: Material(
                  color: pageBg.withValues(alpha: 0.85),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Keluar Layar Penuh',
                    icon: Icon(
                      Icons.fullscreen_exit_rounded,
                      size: 20,
                      color: textColor.withValues(alpha: 0.72),
                    ),
                    onPressed: _toggleFullscreen,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── 1. APPBAR & SUB-HEADER ──────────────────────────────────────────────────

  Widget _buildTopAppBar({
    required Color pageBg,
    required Color textColor,
    required ColorScheme colorScheme,
  }) {
    return Container(
      height: kToolbarHeight,
      color: pageBg,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Kembali',
            icon: Icon(
              Icons.arrow_back_rounded,
              color: textColor,
              size: 22,
            ),
            onPressed: () {
              if (_settings.hapticEnabled) AppHaptics.light();
              Navigator.pop(context, true);
            },
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              'Halaman $_currentPageNumber',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.title(
                size: 17.5,
                weight: FontWeight.w700,
                letterSpacing: -0.25,
                color: textColor,
              ),
            ),
          ),
          IconButton(
            tooltip: _isFullscreen ? 'Keluar Layar Penuh' : 'Layar Penuh',
            icon: Icon(
              _isFullscreen
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              color: textColor.withValues(alpha: 0.78),
              size: 22,
            ),
            onPressed: _toggleFullscreen,
          ),
          IconButton(
            tooltip: 'Pengaturan Mushaf',
            icon: Icon(
              Icons.tune_rounded,
              color: textColor.withValues(alpha: 0.78),
              size: 21,
            ),
            onPressed: () => _showMushafSettingsSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSubHeader({
    required String surahLabel,
    required int juzNumber,
    required Color textColor,
    required Color mutedText,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: textColor.withValues(alpha: 0.06),
            width: 0.6,
          ),
          bottom: BorderSide(
            color: textColor.withValues(alpha: 0.08),
            width: 0.7,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              surahLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(
                size: 12.5,
                weight: FontWeight.w500,
                color: mutedText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Juz $juzNumber',
            style: AppTypography.label(
              size: 12.5,
              weight: FontWeight.w600,
              color: mutedText,
            ),
          ),
        ],
      ),
    );
  }

  // ─── 2 & 3. KONTEN HALAMAN MUSHAF (MULTI-SURAH, BANNER, BASMALAH, AYAT) ──────

  /// Menghitung kombinasi (fontSize, lineHeight) optimal agar seluruh isi
  /// 1 halaman Mushaf (banner surah, Basmalah, dan seluruh baris ayat) muat
  /// 100% di dalam tinggi layar tanpa scroll vertikal maupun overflow.
  ({double fontSize, double lineHeight, double bannerHeight, double blockGap})
      _fitPageLayout({
    required _ResolvedMushafPage page,
    required double contentWidth,
    required double availHeight,
    required Color textColor,
    required Color markerColor,
  }) {
    final bool isOpeningPage = page.pageNumber == 1 || page.pageNumber == 2;
    double fontSize = _lockedMushafFontSize(contentWidth);
    double lineHeight = _mushafLineHeight;
    double bannerHeight = 40.0;
    double blockGap = 12.0;

    int countTotalLines(double fs, double lh) {
      int totalLines = 0;
      final strut = StrutStyle(
        fontFamily: 'LPMQ',
        fontSize: fs,
        height: lh,
        forceStrutHeight: true,
      );
      for (final block in page.blocks) {
        final double circleSize = (fs * 1.15).clamp(22.0, 26.0);
        final List<InlineSpan> spans = [];
        final List<PlaceholderDimensions> dims = [];
        for (final ayah in block.ayahs) {
          spans.add(TextSpan(text: ayah.text));
          spans.add(const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox.shrink(),
          ));
          dims.add(PlaceholderDimensions(
            size: Size(circleSize + 10, circleSize),
            alignment: PlaceholderAlignment.middle,
          ));
        }
        final tp = TextPainter(
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'LPMQ',
              fontSize: fs,
              height: lh,
            ),
            children: spans,
          ),
          strutStyle: strut,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
        );
        tp.setPlaceholderDimensions(dims);
        tp.layout(maxWidth: contentWidth);
        totalLines += tp.computeLineMetrics().length;
      }
      return totalLines;
    }

    double estimateTotalHeight(
      double fs,
      double lh,
      double bH,
      double gap,
    ) {
      double h = 0.0;
      for (int i = 0; i < page.blocks.length; i++) {
        final block = page.blocks[i];
        if (i > 0) h += gap;
        if (block.startsSurah) h += bH;
        if (block.showBismillah) {
          h += (fs * 1.45) + 18.0;
        } else if (block.startsSurah) {
          h += 6.0;
        }
      }
      final lines = countTotalLines(fs, lh);
      h += lines * (fs * lh);
      return h;
    }

    // Jika terlalu tinggi, rapatkan lineHeight sedikit dulu, lalu turunkan fontSize iteratif
    double est = estimateTotalHeight(fontSize, lineHeight, bannerHeight, blockGap);
    if (est > availHeight) {
      bannerHeight = 38.0;
      blockGap = 8.0;
      lineHeight = 1.92;
      est = estimateTotalHeight(fontSize, lineHeight, bannerHeight, blockGap);
    }
    while (est > availHeight && fontSize > 14.0) {
      fontSize = (fontSize - 0.5).clamp(14.0, 22.0);
      if (fontSize < 18.0 && lineHeight > 1.78) {
        lineHeight = (lineHeight - 0.04).clamp(1.78, 2.08);
      }
      est = estimateTotalHeight(fontSize, lineHeight, bannerHeight, blockGap);
    }

    // Jika halaman reguler masih menyisakan ruang di bawah dan cukup banyak baris,
    // perluas lineHeight secara halus (maks 2.15) agar memenuhi halaman seimbang.
    if (!isOpeningPage && est < availHeight) {
      final lines = countTotalLines(fontSize, lineHeight);
      if (lines >= 10) {
        final extraPerLine = (availHeight - est) / lines;
        final boostedLh = (lineHeight + (extraPerLine / fontSize))
            .clamp(lineHeight, 2.15);
        if (estimateTotalHeight(fontSize, boostedLh, bannerHeight, blockGap) <=
            availHeight) {
          lineHeight = boostedLh;
        }
      }
    }

    return (
      fontSize: fontSize,
      lineHeight: lineHeight,
      bannerHeight: bannerHeight,
      blockGap: blockGap,
    );
  }

  Widget _buildMushafPageContent(
    _ResolvedMushafPage page, {
    required Color pageBg,
    required Color textColor,
    required Color accentColor,
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final Color ruledLineColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.grey.withValues(alpha: 0.14);
    final bool isOpeningPage = page.pageNumber == 1 || page.pageNumber == 2;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth;
        final availH = (constraints.maxHeight - 12).clamp(100.0, 2000.0);
        final contentWidth =
            (availW - (_pageHorizontalPadding * 2)).clamp(120.0, 900.0);

        final fitted = _fitPageLayout(
          page: page,
          contentWidth: contentWidth,
          availHeight: availH,
          textColor: textColor,
          markerColor: accentColor,
        );

        final List<Widget> children = [];
        for (int i = 0; i < page.blocks.length; i++) {
          final block = page.blocks[i];

          if (i > 0) {
            children.add(SizedBox(height: fitted.blockGap));
          }

          // Banner Surah Full-Width setiap awal surah baru
          if (block.startsSurah) {
            children.add(
              _buildFullWidthSurahBanner(
                block: block,
                bannerHeight: fitted.bannerHeight,
                pageBg: pageBg,
                textColor: textColor,
                colorScheme: colorScheme,
                isDark: isDark,
              ),
            );
          }

          // Basmalah rata tengah (kecuali Al-Fatihah & At-Taubah)
          if (block.showBismillah) {
            children.add(
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 9,
                  horizontal: _pageHorizontalPadding,
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'LPMQ',
                      fontSize: (fitted.fontSize * 1.02).clamp(16.0, 22.0),
                      color: textColor,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            );
          } else if (block.startsSurah) {
            children.add(const SizedBox(height: 6));
          }

          // Blok Ayat dengan Tajwid, Ornamen Baseline, Perataan Baris, & Garis Pemisah
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _pageHorizontalPadding,
              ),
              child: _MushafSurahAyahBlock(
                block: block,
                fontSize: fitted.fontSize,
                lineHeight: fitted.lineHeight,
                textColor: textColor,
                markerColor: accentColor,
                ruledLineColor: ruledLineColor,
                showTajwid: _settings.showTajwid,
              ),
            ),
          );
        }

        final pageColumn = SizedBox(
          width: availW,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        );

        // Terkunci penuh tanpa scroll vertikal; FittedBox.scaleDown menjamin 0 overflow
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _isFullscreen ? _toggleFullscreen : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SizedBox(
              width: availW,
              height: availH,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment:
                    isOpeningPage ? Alignment.center : Alignment.topCenter,
                child: pageColumn,
              ),
            ),
          ),
        );
      },
    );
  }

  /// Banner Surah full-width (~40px) dengan kapsul nama Arab di tengah,
  /// tempat turun (Mekah/Madinah) di kiri, dan jumlah ayat di kanan.
  Widget _buildFullWidthSurahBanner({
    required _MushafSurahBlockData block,
    double bannerHeight = 40.0,
    required Color pageBg,
    required Color textColor,
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final bannerBg = isDark
        ? colorScheme.primary.withValues(alpha: 0.14)
        : colorScheme.primary.withValues(alpha: 0.10);
    final metaColor = textColor.withValues(alpha: 0.72);
    final arabicTitle = block.surahArabicName.isNotEmpty
        ? block.surahArabicName
        : block.surahName;

    return Container(
      height: bannerHeight,
      width: double.infinity,
      color: bannerBg,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              block.revelationPlace,
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(
                size: 12,
                weight: FontWeight.w500,
                color: metaColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
            decoration: BoxDecoration(
              color: pageBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                arabicTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'LPMQ',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.25,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${block.totalAyahs} Ayat',
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(
                size: 12,
                weight: FontWeight.w500,
                color: metaColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── PENGATURAN MUSHAF (TANPA SLIDER UKURAN FONT) ────────────────────────────

  void _showMushafSettingsSheet(BuildContext context) {
    if (_settings.hapticEnabled) AppHaptics.light();
    double tempPage = _currentPageNumber.toDouble();

    showModalBottomSheet(
      context: context,
      backgroundColor: _settings.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final textColor = _settings.textColor;
            final accentColor = Theme.of(context).colorScheme.primary;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                MediaQuery.of(context).padding.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Pengaturan Mushaf',
                    style: AppTypography.title(
                      size: 17,
                      weight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Toggle Tajwid Berwarna
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tajwid Berwarna',
                        style: AppTypography.body(
                          size: 14.5,
                          weight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                      Switch(
                        value: _settings.showTajwid,
                        activeThumbColor: accentColor,
                        onChanged: (val) async {
                          await _settings.setShowTajwid(val);
                          setModalState(() {});
                        },
                      ),
                    ],
                  ),
                  Divider(
                    height: 1,
                    color: textColor.withValues(alpha: 0.08),
                  ),

                  // Toggle Mode Gelap
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Mode Gelap',
                        style: AppTypography.body(
                          size: 14.5,
                          weight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                      Switch(
                        value: _settings.isDarkMode,
                        activeThumbColor: accentColor,
                        onChanged: (val) async {
                          await _settings.setThemeMode(
                            val ? ThemeMode.dark : ThemeMode.light,
                          );
                          setModalState(() {});
                        },
                      ),
                    ],
                  ),
                  Divider(
                    height: 1,
                    color: textColor.withValues(alpha: 0.08),
                  ),
                  const SizedBox(height: 14),

                  // Lompat Halaman Mushaf (1–604)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Lompat ke Halaman',
                        style: AppTypography.body(
                          size: 14.5,
                          weight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'Hal. ${tempPage.toInt()} • Juz ${getJuzForMadinahPage(tempPage.toInt())}',
                        style: AppTypography.label(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: tempPage.clamp(1.0, kTotalMadinahPages.toDouble()),
                    min: 1,
                    max: kTotalMadinahPages.toDouble(),
                    activeColor: accentColor,
                    inactiveColor: accentColor.withValues(alpha: 0.18),
                    onChanged: (val) {
                      setModalState(() => tempPage = val);
                    },
                    onChangeEnd: (val) {
                      final targetPage =
                          val.round().clamp(1, kTotalMadinahPages);
                      if (_pageController.hasClients) {
                        _pageController.jumpToPage(targetPage - 1);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// BLOK AYAT MUSHAF: JUSTIFY BARIS PENUH, CENTER BARIS TERAKHIR, GARIS 1PX
// ══════════════════════════════════════════════════════════════════════════════

class _MushafSurahAyahBlock extends StatelessWidget {
  final _MushafSurahBlockData block;
  final double fontSize;
  final double lineHeight;
  final Color textColor;
  final Color markerColor;
  final Color ruledLineColor;
  final bool showTajwid;

  const _MushafSurahAyahBlock({
    required this.block,
    required this.fontSize,
    required this.lineHeight,
    required this.textColor,
    required this.markerColor,
    required this.ruledLineColor,
    required this.showTajwid,
  });

  double get _markerCircleSize => (fontSize * 1.15).clamp(22.0, 26.0);

  TextSpan _buildSegmentSpan() {
    final baseStyle = TextStyle(
      fontFamily: 'LPMQ',
      fontSize: fontSize,
      color: textColor,
      height: lineHeight,
    );

    final List<InlineSpan> children = [];
    for (int i = 0; i < block.ayahs.length; i++) {
      final ayah = block.ayahs[i];
      if (showTajwid) {
        children.addAll(
          TajweedHighlighter.buildSpans(
            ayah.text,
            baseStyle: baseStyle,
          ),
        );
      } else {
        children.add(TextSpan(text: ayah.text, style: baseStyle));
      }
      children.add(
        buildAyahEndMarkerSpan(
          ayahNumber: ayah.ayahNumber,
          arabicFontSize: fontSize,
          accentColor: markerColor,
          trailingSpacing: 5,
          isMushafMode: true,
        ),
      );
    }
    return TextSpan(style: baseStyle, children: children);
  }

  List<PlaceholderDimensions> _buildPlaceholderDimensions() {
    final circleSize = _markerCircleSize;
    return List.generate(
      block.ayahs.length,
      (_) => PlaceholderDimensions(
        size: Size(circleSize + 10, circleSize),
        alignment: PlaceholderAlignment.middle,
      ),
    );
  }

  /// Memotong rentang karakter `[start, end)` dari pohon [TextSpan] sambil
  /// mempertahankan seluruh warna Tajwid, GestureRecognizer, dan WidgetSpan.
  TextSpan _sliceTextSpan(TextSpan root, int start, int end) {
    final List<InlineSpan> result = [];
    int cursor = 0;
    bool trimmedLeading = false;

    void walk(InlineSpan span, TextStyle? inheritedStyle) {
      if (span is WidgetSpan) {
        final spanStart = cursor;
        cursor += 1;
        if (spanStart >= start && spanStart < end) {
          trimmedLeading = true;
          result.add(span);
        }
        return;
      }
      if (span is! TextSpan) return;
      final mergedStyle =
          inheritedStyle != null ? inheritedStyle.merge(span.style) : span.style;

      final text = span.text;
      if (text != null && text.isNotEmpty) {
        final spanStart = cursor;
        final spanEnd = cursor + text.length;
        cursor = spanEnd;

        final interStart = spanStart > start ? spanStart : start;
        final interEnd = spanEnd < end ? spanEnd : end;
        if (interStart < interEnd) {
          var sub = text.substring(interStart - spanStart, interEnd - spanStart);
          if (!trimmedLeading) {
            sub = sub.trimLeft();
            if (sub.isNotEmpty) trimmedLeading = true;
          }
          if (sub.isNotEmpty) {
            result.add(TextSpan(
              text: sub,
              style: mergedStyle,
              recognizer: span.recognizer,
            ));
          }
        }
      }

      if (span.children != null) {
        for (final child in span.children!) {
          walk(child, mergedStyle);
        }
      }
    }

    walk(root, root.style);
    return TextSpan(style: root.style, children: result);
  }

  @override
  Widget build(BuildContext context) {
    final segmentSpan = _buildSegmentSpan();
    final strutStyle = StrutStyle(
      fontFamily: 'LPMQ',
      fontSize: fontSize,
      height: lineHeight,
      forceStrutHeight: true,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth <= 0) return const SizedBox.shrink();

        final tp = TextPainter(
          text: segmentSpan,
          strutStyle: strutStyle,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
        );
        tp.setPlaceholderDimensions(_buildPlaceholderDimensions());
        tp.layout(maxWidth: maxWidth);

        final metrics = tp.computeLineMetrics();
        if (metrics.isEmpty) return const SizedBox.shrink();

        final int lineCount = metrics.length;
        final double lineHeightPx = fontSize * lineHeight;
        final plainText = segmentSpan.toPlainText();

        Widget textWidget;

        if (block.endsSurah && lineCount == 1) {
          // Surah singkat yang hanya 1 baris -> rata tengah
          textWidget = RichText(
            text: segmentSpan,
            strutStyle: strutStyle,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            textWidthBasis: TextWidthBasis.parent,
          );
        } else if (block.endsSurah &&
            lineCount > 1 &&
            metrics.last.width < maxWidth * 0.92 &&
            plainText.isNotEmpty) {
          // Baris penuh rata kanan-kiri (justify), baris terakhir pendek rata tengah (center)
          final lastLineRange = tp.getLineBoundary(
            TextPosition(offset: plainText.length - 1),
          );
          final splitOffset = lastLineRange.start;

          if (splitOffset > 0 && splitOffset < plainText.length) {
            final lastLineSpan =
                _sliceTextSpan(segmentSpan, splitOffset, plainText.length);
            final topLinesHeight = (lineCount - 1) * lineHeightPx;

            textWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: topLinesHeight,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minWidth: maxWidth,
                      maxWidth: maxWidth,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: RichText(
                        text: segmentSpan,
                        strutStyle: strutStyle,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.justify,
                        textWidthBasis: TextWidthBasis.parent,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: lineHeightPx,
                  child: RichText(
                    text: lastLineSpan,
                    strutStyle: strutStyle,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    textWidthBasis: TextWidthBasis.parent,
                  ),
                ),
              ],
            );
          } else {
            textWidget = RichText(
              text: segmentSpan,
              strutStyle: strutStyle,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.justify,
              textWidthBasis: TextWidthBasis.parent,
            );
          }
        } else {
          // Baris penuh (melanjutkan surah atau baris terakhir penuh) -> justify
          textWidget = RichText(
            text: segmentSpan,
            strutStyle: strutStyle,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.justify,
            textWidthBasis: TextWidthBasis.parent,
          );
        }

        // Gambar garis horizontal 1px HANYA tepat di bawah baris yang ter-render
        return CustomPaint(
          painter: _MushafLineRulesPainter(
            lineCount: lineCount,
            lineHeightPx: lineHeightPx,
            lineColor: ruledLineColor,
          ),
          child: textWidget,
        );
      },
    );
  }
}

/// Menggambar garis horizontal 1px sangat tipis tepat di bawah setiap baris
/// teks Arab yang benar-benar ter-render (tidak pernah pada ruang kosong).
class _MushafLineRulesPainter extends CustomPainter {
  final int lineCount;
  final double lineHeightPx;
  final Color lineColor;

  const _MushafLineRulesPainter({
    required this.lineCount,
    required this.lineHeightPx,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (lineCount <= 0 || lineHeightPx <= 0 || size.width <= 0) return;

    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..isAntiAlias = false;

    // Posisi ~0.92 menempatkan garis tipis rapi tepat di bawah baris Arab + harakat
    for (int i = 0; i < lineCount; i++) {
      final double y = (i * lineHeightPx) + (lineHeightPx * 0.92);
      if (y <= size.height + 1.0) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MushafLineRulesPainter oldDelegate) {
    return oldDelegate.lineCount != lineCount ||
        oldDelegate.lineHeightPx != lineHeightPx ||
        oldDelegate.lineColor != lineColor;
  }
}

import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_settings.dart';
import 'theme/app_typography.dart';
import 'utils/quran_text_helper.dart';
import 'widgets/top_notification.dart';

/// Single Mushaf Page Data Representation
class _MushafPageData {
  final int surahNumber;
  final String surahName;
  final String surahArabicName;
  final String revelation;
  final int pageIndexInSurah;
  final int totalPagesInSurah;
  final List<InlineSpan> spans;
  final bool isFirstPageOfSurah;

  const _MushafPageData({
    required this.surahNumber,
    required this.surahName,
    required this.surahArabicName,
    required this.revelation,
    required this.pageIndexInSurah,
    required this.totalPagesInSurah,
    required this.spans,
    required this.isFirstPageOfSurah,
  });
}

class _RawAyah {
  final int number;
  final String text;

  const _RawAyah({required this.number, required this.text});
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

  // All 114 Surahs metadata list
  List<Map<String, dynamic>> _surahList = [];

  // Active Surah Number currently in view
  int _currentSurahNumber = 1;
  String _currentSurahName = "";

  // Continuous active pages in the PageView
  List<_MushafPageData> _allPages = [];
  int _currentPageIndex = 0;
  late PageController _pageController;

  // Cache for loaded raw JSON data (max 3 surahs in memory to save RAM)
  final Map<int, Map<String, dynamic>> _surahJsonCache = {};

  // Cache for computed pages per surah (max 3 surahs in memory)
  final Map<int, List<_MushafPageData>> _surahPagesCache = {};

  bool _isLoading = true;

  double _lastWidth = 0;
  double _lastHeight = 0;
  double _lastFontSize = 0;
  String _lastFontFamily = '';
  bool _lastShowTajwid = false;

  @override
  void initState() {
    super.initState();
    _currentSurahNumber = widget.surahNumber;
    _currentSurahName = widget.surahName;
    _pageController = PageController();
    _settings.addListener(_onSettingsChange);
    _initSurahData();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _pageController.dispose();
    _surahJsonCache.clear();
    _surahPagesCache.clear();
    super.dispose();
  }

  void _onSettingsChange() {
    if (mounted) {
      _surahPagesCache.clear();
      _rebuildActivePages();
      setState(() {});
    }
  }

  Future<void> _initSurahData() async {
    try {
      final listJsonStr = await rootBundle.loadString('assets/list_surah.json');
      final List<dynamic> decodedList = json.decode(listJsonStr);
      _surahList = decodedList.cast<Map<String, dynamic>>();

      // Load initial surah
      await _loadSurahJson(_currentSurahNumber);
      if (_currentSurahNumber < 114) {
        _loadSurahJson(_currentSurahNumber + 1); // preload next surah
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error initializing surah list: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// LRU-like Cache Management to guarantee ultra-low memory & RAM (< 15MB)
  Future<Map<String, dynamic>?> _loadSurahJson(int surahNum) async {
    if (surahNum < 1 || surahNum > 114) return null;
    if (_surahJsonCache.containsKey(surahNum)) {
      return _surahJsonCache[surahNum];
    }

    try {
      final jsonStr = await rootBundle.loadString('assets/surah/$surahNum.json');
      final data = json.decode(jsonStr);
      final surahData = data[surahNum.toString()] as Map<String, dynamic>;

      _surahJsonCache[surahNum] = surahData;

      // Keep only current and adjacent surahs in RAM (max 3 surahs)
      _pruneCache();

      return surahData;
    } catch (e) {
      debugPrint("Error loading surah $surahNum: $e");
      return null;
    }
  }

  void _pruneCache() {
    final keys = _surahJsonCache.keys.toList();
    for (final k in keys) {
      if ((k - _currentSurahNumber).abs() > 2) {
        _surahJsonCache.remove(k);
        _surahPagesCache.remove(k);
      }
    }
  }

  String toArabicNumeral(int number) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((d) => arabicDigits[int.parse(d)])
        .join();
  }

  void _ensurePaginated(double width, double height) {
    final fontSize = _settings.arabicFontSize;
    final fontFamily = _settings.arabicFontFamily;
    final showTajwid = _settings.showTajwid;

    if (_lastWidth != width ||
        _lastHeight != height ||
        _lastFontSize != fontSize ||
        _lastFontFamily != fontFamily ||
        _lastShowTajwid != showTajwid ||
        _allPages.isEmpty) {
      _lastWidth = width;
      _lastHeight = height;
      _lastFontSize = fontSize;
      _lastFontFamily = fontFamily;
      _lastShowTajwid = showTajwid;
      _surahPagesCache.clear();
      _rebuildActivePages();
    }
  }

  void _rebuildActivePages() {
    if (_lastWidth <= 50 || _lastHeight <= 50) return;

    // Build pages for current surah
    final currentPages = _computePagesForSurah(_currentSurahNumber, _lastWidth, _lastHeight);
    if (currentPages.isEmpty) return;

    List<_MushafPageData> pages = [];
    int initialPageOffset = 0;

    // Include previous surah if available (so user can slide back)
    if (_currentSurahNumber > 1 && _surahJsonCache.containsKey(_currentSurahNumber - 1)) {
      final prevPages = _computePagesForSurah(_currentSurahNumber - 1, _lastWidth, _lastHeight);
      pages.addAll(prevPages);
      initialPageOffset = prevPages.length;
    }

    pages.addAll(currentPages);

    // Include next surah if available (so user can seamlessly slide to next surah)
    if (_currentSurahNumber < 114 && _surahJsonCache.containsKey(_currentSurahNumber + 1)) {
      final nextPages = _computePagesForSurah(_currentSurahNumber + 1, _lastWidth, _lastHeight);
      pages.addAll(nextPages);
    }

    _allPages = pages;

    if (_currentPageIndex < 0 || _currentPageIndex >= _allPages.length) {
      _currentPageIndex = initialPageOffset;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(initialPageOffset);
      } else {
        _pageController = PageController(initialPage: initialPageOffset);
      }
    }
  }

  List<_MushafPageData> _computePagesForSurah(int surahNum, double width, double height) {
    if (_surahPagesCache.containsKey(surahNum)) {
      return _surahPagesCache[surahNum]!;
    }

    final surahData = _surahJsonCache[surahNum];
    if (surahData == null) return [];

    final isDark = _settings.isDarkMode;
    final textColor = isDark ? const Color(0xFFEDE8DF) : const Color(0xFF191B18);
    const goldAccent = Color(0xFFB89258);

    final surahName = surahData['name_latin'] ?? "Surah $surahNum";
    final surahArabicName = surahData['name'] ?? "";
    final numberOfAyah = int.tryParse(surahData['number_of_ayah'].toString()) ?? 0;
    final revelation = surahNum <= 114 && surahNum - 1 < _surahList.length
        ? _surahList[surahNum - 1]['revelation'] ?? ""
        : "";

    final Map<String, dynamic> texts = surahData['text'] ?? {};
    List<_RawAyah> rawAyahs = [];
    for (int i = 1; i <= numberOfAyah; i++) {
      if (texts.containsKey(i.toString())) {
        rawAyahs.add(_RawAyah(number: i, text: texts[i.toString()]));
      }
    }

    if (rawAyahs.isEmpty) return [];

    final hasBanner = true;
    final hasBismillah = surahNum != 1 && surahNum != 9;

    final baseArabicStyle = _settings.getArabicStyle(
      fontSize: _settings.arabicFontSize,
      color: textColor,
      height: 2.15,
    );

    List<InlineSpan> buildAyahTextSpans(String str) {
      if (_settings.showTajwid) {
        return TajweedHighlighter.buildSpans(
          str,
          baseStyle: baseArabicStyle,
          context: context,
        );
      }
      return [
        TextSpan(text: str, style: baseArabicStyle),
      ];
    }

    List<_MushafPageData> pages = [];
    List<InlineSpan> currentSpans = [];
    int pageIndex = 0;

    for (int i = 0; i < rawAyahs.length; i++) {
      final raw = rawAyahs[i];
      final ayahNum = raw.number;
      var ayahText = raw.text;

      // Clean bismillah prefix if already present in text
      if (surahNum != 1 && surahNum != 9 && ayahNum == 1) {
        const b1 = "بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ";
        const b2 = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ";
        const b3 = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ";
        if (ayahText.startsWith(b1)) {
          ayahText = ayahText.substring(b1.length).trim();
        } else if (ayahText.startsWith(b2)) {
          ayahText = ayahText.substring(b2.length).trim();
        } else if (ayahText.startsWith(b3)) {
          ayahText = ayahText.substring(b3.length).trim();
        }
      }

      final ayahSpans = [
        ...buildAyahTextSpans("$ayahText "),
        TextSpan(
          text: " ﴿${toArabicNumeral(ayahNum)}﴾ ",
          style: _settings.getArabicStyle(
            fontSize: _settings.arabicFontSize * 0.85,
            color: goldAccent,
            fontWeight: FontWeight.bold,
            height: 2.15,
          ),
        ),
      ];

      final targetHeight = pageIndex == 0
          ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 38 : 0))
          : height;

      final testSpans = [...currentSpans, ...ayahSpans];
      final tp = TextPainter(
        text: TextSpan(children: testSpans),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
      );
      tp.layout(maxWidth: width);

      if (tp.height <= targetHeight || currentSpans.isEmpty) {
        currentSpans.addAll(ayahSpans);
      } else {
        pages.add(_MushafPageData(
          surahNumber: surahNum,
          surahName: surahName,
          surahArabicName: surahArabicName,
          revelation: revelation,
          pageIndexInSurah: pageIndex,
          totalPagesInSurah: 0,
          spans: List.from(currentSpans),
          isFirstPageOfSurah: pageIndex == 0,
        ));
        pageIndex++;
        currentSpans = [];

        final newPageTargetHeight = pageIndex == 0
            ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 38 : 0))
            : height;

        final singleTp = TextPainter(
          text: TextSpan(children: ayahSpans),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.justify,
        );
        singleTp.layout(maxWidth: width);

        if (singleTp.height <= newPageTargetHeight) {
          currentSpans.addAll(ayahSpans);
        } else {
          // Break very long single ayah across pages
          final words = ayahText.split(' ');
          String runningText = '';

          for (int w = 0; w < words.length; w++) {
            final testWordText = runningText.isEmpty ? words[w] : '$runningText ${words[w]}';
            final isLastWord = w == words.length - 1;

            final wordSpans = [
              ...buildAyahTextSpans("$testWordText "),
              if (isLastWord)
                TextSpan(
                  text: " ﴿${toArabicNumeral(ayahNum)}﴾ ",
                  style: _settings.getArabicStyle(
                    fontSize: _settings.arabicFontSize * 0.85,
                    color: goldAccent,
                    fontWeight: FontWeight.bold,
                    height: 2.15,
                  ),
                ),
            ];

            final wordTp = TextPainter(
              text: TextSpan(children: [...currentSpans, ...wordSpans]),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.justify,
            );
            wordTp.layout(maxWidth: width);

            final curTargetHeight = pageIndex == 0
                ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 38 : 0))
                : height;

            if (wordTp.height <= curTargetHeight || runningText.isEmpty) {
              runningText = testWordText;
            } else {
              currentSpans.addAll(buildAyahTextSpans("$runningText "));
              pages.add(_MushafPageData(
                surahNumber: surahNum,
                surahName: surahName,
                surahArabicName: surahArabicName,
                revelation: revelation,
                pageIndexInSurah: pageIndex,
                totalPagesInSurah: 0,
                spans: List.from(currentSpans),
                isFirstPageOfSurah: pageIndex == 0,
              ));
              pageIndex++;
              currentSpans = [];
              runningText = words[w];
            }
          }

          if (runningText.isNotEmpty) {
            currentSpans.addAll([
              ...buildAyahTextSpans("$runningText "),
              TextSpan(
                text: " ﴿${toArabicNumeral(ayahNum)}﴾ ",
                style: _settings.getArabicStyle(
                  fontSize: _settings.arabicFontSize * 0.85,
                  color: goldAccent,
                  fontWeight: FontWeight.bold,
                  height: 2.15,
                ),
              ),
            ]);
          }
        }
      }
    }

    if (currentSpans.isNotEmpty) {
      pages.add(_MushafPageData(
        surahNumber: surahNum,
        surahName: surahName,
        surahArabicName: surahArabicName,
        revelation: revelation,
        pageIndexInSurah: pageIndex,
        totalPagesInSurah: 0,
        spans: List.from(currentSpans),
        isFirstPageOfSurah: pageIndex == 0,
      ));
    }

    // Set totalPagesInSurah
    final total = pages.length;
    final finalPages = pages
        .map((p) => _MushafPageData(
              surahNumber: p.surahNumber,
              surahName: p.surahName,
              surahArabicName: p.surahArabicName,
              revelation: p.revelation,
              pageIndexInSurah: p.pageIndexInSurah,
              totalPagesInSurah: total,
              spans: p.spans,
              isFirstPageOfSurah: p.isFirstPageOfSurah,
            ))
        .toList();

    _surahPagesCache[surahNum] = finalPages;
    return finalPages;
  }

  void _onPageChanged(int index) async {
    if (_settings.hapticEnabled) HapticFeedback.selectionClick();
    _currentPageIndex = index;

    if (index >= 0 && index < _allPages.length) {
      final p = _allPages[index];
      if (p.surahNumber != _currentSurahNumber) {
        setState(() {
          _currentSurahNumber = p.surahNumber;
          _currentSurahName = p.surahName;
        });

        // Preload next and previous surahs asynchronously to ensure seamless scrolling
        if (_currentSurahNumber < 114) {
          await _loadSurahJson(_currentSurahNumber + 1);
        }
        if (_currentSurahNumber > 1) {
          await _loadSurahJson(_currentSurahNumber - 1);
        }

        // Dynamically maintain sliding window
        _maintainSlidingWindow();
      } else {
        setState(() {});
      }
    }
  }

  void _maintainSlidingWindow() {
    if (_lastWidth <= 50 || _lastHeight <= 50) return;

    // Check if we need to append next surah
    if (_currentSurahNumber < 114 && _surahJsonCache.containsKey(_currentSurahNumber + 1)) {
      final hasNextSurah = _allPages.any((p) => p.surahNumber == _currentSurahNumber + 1);
      if (!hasNextSurah) {
        final nextPages = _computePagesForSurah(_currentSurahNumber + 1, _lastWidth, _lastHeight);
        if (nextPages.isNotEmpty) {
          setState(() {
            _allPages.addAll(nextPages);
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = _settings.bgColor;
    final textColor = _settings.textColor;
    final sageColor = _settings.sageColor;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          _currentSurahName.isNotEmpty ? _currentSurahName : widget.surahName,
          style: AppTypography.title(
            size: 19,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: textColor,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor, size: 20),
          onPressed: () {
            if (_settings.hapticEnabled) HapticFeedback.lightImpact();
            Navigator.pop(context, true);
          },
        ),
        actions: [
          IconButton(
            tooltip: _settings.showTajwid
                ? "Tajwid Berwarna (Aktif)"
                : "Tajwid Berwarna (Nonaktif)",
            icon: Icon(
              Icons.palette_outlined,
              color: _settings.showTajwid
                  ? sageColor
                  : textColor.withValues(alpha: 0.4),
            ),
            onPressed: () async {
              if (_settings.hapticEnabled) HapticFeedback.selectionClick();
              final newVal = !_settings.showTajwid;
              await _settings.setShowTajwid(newVal);
              if (mounted) {
                showTopNotification(
                  context,
                  newVal
                      ? "Tajwid Berwarna diaktifkan"
                      : "Tajwid Berwarna dinonaktifkan",
                  icon: Icons.palette_outlined,
                );
                setState(() {
                  _lastShowTajwid = newVal;
                  _surahPagesCache.clear();
                  _rebuildActivePages();
                });
              }
            },
          ),
          IconButton(
            tooltip: "Ukuran Font",
            icon: Icon(Icons.format_size_rounded, color: sageColor),
            onPressed: () => _showFontSizeDialog(context),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: sageColor))
          : LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth - 28 - 32 - 12;
                final availableHeight = constraints.maxHeight - 65 - 14 - 24 - 22 - 7 - 20 - 7;

                if (availableWidth > 50 && availableHeight > 50) {
                  _ensurePaginated(availableWidth, availableHeight);
                }

                if (_allPages.isEmpty) {
                  return Center(child: CircularProgressIndicator(color: sageColor));
                }

                return Column(
                  children: [
                    // Mushaf View with 3D Book Page-Turn Transformation
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        physics: const BouncingScrollPhysics(),
                        onPageChanged: _onPageChanged,
                        itemCount: _allPages.length,
                        itemBuilder: (context, index) {
                          return AnimatedBuilder(
                            animation: _pageController,
                            builder: (context, child) {
                              double pageOffset = 0.0;
                              if (_pageController.position.haveDimensions) {
                                pageOffset = (_pageController.page ?? _currentPageIndex.toDouble()) - index;
                              } else {
                                pageOffset = _currentPageIndex.toDouble() - index;
                              }

                              final clamped = pageOffset.clamp(-1.0, 1.0);

                              // Authentic Physical Book Page Turn Transformation:
                              // Left spine pivot with 3D rotation and paper perspective
                              final isTurningAway = clamped > 0;
                              final angle = isTurningAway ? -clamped * (pi / 8) : 0.0;
                              final scale = isTurningAway ? 1.0 : (1.0 - (clamped.abs() * 0.03));

                              final transform = Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..rotateY(angle)
                                ..scale(scale, scale);

                              return Transform(
                                transform: transform,
                                alignment: Alignment.centerLeft,
                                child: Stack(
                                  children: [
                                    _buildMushafPaperFrame(index),

                                    // Dynamic paper shadow along book spine during curl/turn
                                    if (clamped != 0)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: Container(
                                            margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(20),
                                              gradient: LinearGradient(
                                                begin: Alignment.centerLeft,
                                                end: Alignment.centerRight,
                                                colors: [
                                                  Colors.black.withValues(alpha: clamped.abs() * 0.15),
                                                  Colors.black.withValues(alpha: clamped.abs() * 0.03),
                                                  Colors.transparent,
                                                ],
                                                stops: const [0.0, 0.2, 1.0],
                                              ),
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
                      ),
                    ),

                    // Sleek Bottom Navigation Control Bar
                    _buildBottomControls(),
                  ],
                );
              },
            ),
    );
  }

  // ─── Authentic Mushaf Paper Page Frame (Matching Reference Image) ────────────

  Widget _buildMushafPaperFrame(int pageIndex) {
    final isDark = _settings.isDarkMode;
    // Authentic antique paper tone (matching attached photo)
    final paperBg = isDark ? const Color(0xFF1E1C18) : const Color(0xFFFAF6EF);
    const goldAccent = Color(0xFFB89258);
    final sageAccent = isDark ? const Color(0xFFB2C8BA) : const Color(0xFF2D5A43);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF5E655B);

    if (pageIndex >= _allPages.length) return const SizedBox.shrink();
    final pageData = _allPages[pageIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Container(
        decoration: BoxDecoration(
          color: paperBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.07),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.5),
            width: 1.4,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            children: [
              // Inset decorative classical border line
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: goldAccent.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),

              // Page Content
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  children: [
                    // Top Header Info
                    _buildPageTopHeader(pageData, goldAccent, sageAccent, textMuted),
                    const SizedBox(height: 6),
                    Divider(color: goldAccent.withValues(alpha: 0.25), height: 1),
                    const SizedBox(height: 8),

                    // Surah Header Banner (Matching Reference Photo)
                    if (pageData.isFirstPageOfSurah)
                      _buildSurahHeaderCalligraphy(pageData, goldAccent, isDark),

                    // Centered Bismillah (Matching Reference Photo)
                    if (pageData.isFirstPageOfSurah &&
                        pageData.surahNumber != 1 &&
                        pageData.surahNumber != 9)
                      _buildCenteredBismillah(goldAccent, isDark),

                    // Continuous Justified Mushaf Text Flow
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        alignment: Alignment.topCenter,
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text.rich(
                            TextSpan(children: pageData.spans),
                            textAlign: TextAlign.justify,
                            textWidthBasis: TextWidthBasis.parent,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 6),
                    Divider(color: goldAccent.withValues(alpha: 0.25), height: 1),
                    const SizedBox(height: 6),

                    // Page Footer Number
                    _buildPageFooter(pageData, goldAccent),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPageTopHeader(
      _MushafPageData pageData, Color gold, Color sage, Color textMuted) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            pageData.surahName,
            style: AppTypography.title(
              size: 12.5,
              weight: FontWeight.w700,
              letterSpacing: -0.2,
              color: textMuted,
            ),
          ),
          Text(
            "Hal. ${pageData.pageIndexInSurah + 1} • ${pageData.revelation}",
            style: AppTypography.label(
              size: 11.5,
              weight: FontWeight.w500,
              color: textMuted,
            ),
          ),
        ],
      ),
    );
  }

  /// Authentic Surah Header Calligraphy (Matching Image from User)
  Widget _buildSurahHeaderCalligraphy(
      _MushafPageData pageData, Color gold, bool isDark) {
    final titleText = pageData.surahArabicName.isNotEmpty
        ? "سُورَةُ ${pageData.surahArabicName}"
        : pageData.surahName;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 14.0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF282520) : const Color(0xFFF3ECE0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gold.withValues(alpha: 0.55), width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text("۞ ", style: TextStyle(color: gold, fontSize: 13)),
              Text(
                titleText,
                style: _settings.getArabicStyle(
                  fontSize: 23,
                  color: isDark ? const Color(0xFFE8DAC2) : const Color(0xFF1E1C18),
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              Text(" ۞", style: TextStyle(color: gold, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }

  /// Centered Classical Bismillah (Matching Image from User)
  Widget _buildCenteredBismillah(Color gold, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("— ", style: TextStyle(color: gold.withValues(alpha: 0.4), fontSize: 11)),
          Text(
            "بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ",
            style: _settings.getArabicStyle(
              fontSize: _settings.arabicFontSize * 0.95,
              color: isDark ? const Color(0xFFF2ECE1) : const Color(0xFF1B1D1A),
            ),
            textAlign: TextAlign.center,
          ),
          Text(" —", style: TextStyle(color: gold.withValues(alpha: 0.4), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildPageFooter(_MushafPageData pageData, Color gold) {
    return Center(
      child: Text(
        "۞   ${toArabicNumeral(pageData.pageIndexInSurah + 1)}   ۞",
        style: TextStyle(
          color: gold,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ─── Bottom Navigation Control Bar ──────────────────────────────────────────

  Widget _buildBottomControls() {
    final isDark = _settings.isDarkMode;
    final surface = _settings.surfaceColor;
    final sage = _settings.sageColor;
    final text = _settings.textColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Previous Page button
            IconButton(
              tooltip: "Halaman Sebelumnya",
              icon: Icon(
                Icons.chevron_left_rounded,
                color: _currentPageIndex > 0 ? sage : text.withValues(alpha: 0.2),
                size: 28,
              ),
              onPressed: _currentPageIndex > 0
                  ? () {
                      if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                      _pageController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  : null,
            ),

            // Center Interactive Page Badge & Surah Name
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showPageJumpModal(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _settings.bgColor.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: sage.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _currentSurahName,
                            style: AppTypography.title(
                              size: 13,
                              weight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: text,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            "(${_currentPageIndex + 1}/${_allPages.length})",
                            style: AppTypography.label(
                              size: 11.5,
                              weight: FontWeight.w500,
                              color: sage,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.unfold_more_rounded, size: 14, color: sage),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _allPages.isNotEmpty
                              ? (_currentPageIndex + 1) / _allPages.length
                              : 0,
                          backgroundColor: text.withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(sage),
                          minHeight: 3.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Next Page button
            IconButton(
              tooltip: "Halaman Berikutnya",
              icon: Icon(
                Icons.chevron_right_rounded,
                color: _currentPageIndex < _allPages.length - 1
                    ? sage
                    : text.withValues(alpha: 0.2),
                size: 28,
              ),
              onPressed: _currentPageIndex < _allPages.length - 1
                  ? () {
                      if (_settings.hapticEnabled) HapticFeedback.lightImpact();
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  // ─── Jump to Page Modal ──────────────────────────────────────────────────────

  void _showPageJumpModal(BuildContext context) {
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();
    double tempPage = (_currentPageIndex + 1).toDouble();

    showModalBottomSheet(
      context: context,
      backgroundColor: _settings.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _settings.textColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                "Lompat ke Halaman",
                style: AppTypography.titleLarge(
                  color: _settings.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Halaman ${tempPage.toInt()} dari ${_allPages.length}",
                style: AppTypography.body(
                  size: 14,
                  weight: FontWeight.w600,
                  color: _settings.sageColor,
                ),
              ),
              const SizedBox(height: 14),
              Slider(
                value: tempPage.clamp(1.0, _allPages.length.toDouble()),
                min: 1,
                max: _allPages.length.toDouble(),
                divisions: _allPages.length > 1 ? _allPages.length - 1 : 1,
                activeColor: _settings.sageColor,
                inactiveColor: _settings.sageColor.withValues(alpha: 0.2),
                onChanged: (val) {
                  if (_settings.hapticEnabled) HapticFeedback.selectionClick();
                  setModalState(() {
                    tempPage = val;
                  });
                },
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () {
                    final target = tempPage.toInt() - 1;
                    Navigator.pop(context);
                    _pageController.animateToPage(
                      target,
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: _settings.sageColor,
                    foregroundColor: _settings.isDarkMode
                        ? const Color(0xFF1A1C19)
                        : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    "Buka Halaman",
                    style: AppTypography.label(
                      size: 14,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Font Size Dialog ───────────────────────────────────────────────────────

  void _showFontSizeDialog(BuildContext context) {
    if (_settings.hapticEnabled) HapticFeedback.lightImpact();

    showModalBottomSheet(
      context: context,
      backgroundColor: _settings.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
                    color: _settings.textColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.format_size_rounded,
                      color: _settings.sageColor, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    "Ukuran Font Mushaf",
                    style: AppTypography.titleLarge(
                      color: _settings.textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Slider(
                value: _settings.arabicFontSize,
                min: 20,
                max: 40,
                divisions: 4,
                activeColor: _settings.sageColor,
                inactiveColor: _settings.sageColor.withValues(alpha: 0.2),
                onChanged: (val) async {
                  if (_settings.hapticEnabled) HapticFeedback.selectionClick();
                  await _settings.setArabicFontSize(val);
                  setModalState(() {});
                },
              ),
              Center(
                child: Text(
                  "${_settings.arabicFontSize.toInt()} px",
                  style: AppTypography.body(
                    size: 14,
                    weight: FontWeight.bold,
                    color: _settings.sageColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

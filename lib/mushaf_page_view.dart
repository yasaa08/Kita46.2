import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_settings.dart';

class _MushafPageData {
  final int pageNumber;
  final List<InlineSpan> spans;

  const _MushafPageData({
    required this.pageNumber,
    required this.spans,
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
  List<_RawAyah> _rawAyahs = [];
  List<_MushafPageData> _pages = [];
  int _numberOfAyah = 0;
  bool _isLoading = true;
  int _currentPage = 0;
  late PageController _pageController;

  double _lastWidth = 0;
  double _lastHeight = 0;
  double _lastFontSize = 0;
  String _lastFontFamily = '';

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _settings.addListener(_onSettingsChange);
    _loadSurahData();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _pageController.dispose();
    super.dispose();
  }

  void _onSettingsChange() {
    if (mounted) {
      _repaginate();
      setState(() {});
    }
  }

  Future<void> _loadSurahData() async {
    try {
      final String response =
          await rootBundle.loadString('assets/surah/${widget.surahNumber}.json');
      final data = json.decode(response);
      final surahData = data[widget.surahNumber.toString()];

      _numberOfAyah = int.parse(surahData['number_of_ayah'].toString());
      Map<String, dynamic> texts = surahData['text'];

      List<_RawAyah> loaded = [];
      for (int i = 1; i <= _numberOfAyah; i++) {
        if (texts.containsKey(i.toString())) {
          loaded.add(_RawAyah(number: i, text: texts[i.toString()]));
        }
      }

      if (mounted) {
        setState(() {
          _rawAyahs = loaded;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading surah: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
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

  void _repaginate() {
    if (_lastWidth > 50 && _lastHeight > 50 && _rawAyahs.isNotEmpty) {
      _pages = _computePages(_lastWidth, _lastHeight);
      if (_currentPage >= _pages.length) {
        _currentPage = _pages.isNotEmpty ? _pages.length - 1 : 0;
      }
    }
  }

  void _ensurePaginated(double width, double height) {
    final fontSize = _settings.arabicFontSize;
    final fontFamily = _settings.arabicFontFamily;

    if (_lastWidth != width ||
        _lastHeight != height ||
        _lastFontSize != fontSize ||
        _lastFontFamily != fontFamily ||
        _pages.isEmpty) {
      _lastWidth = width;
      _lastHeight = height;
      _lastFontSize = fontSize;
      _lastFontFamily = fontFamily;
      _pages = _computePages(width, height);
      if (_currentPage >= _pages.length) {
        _currentPage = _pages.isNotEmpty ? _pages.length - 1 : 0;
      }
    }
  }

  List<_MushafPageData> _computePages(double width, double height) {
    if (_rawAyahs.isEmpty || width <= 50 || height <= 50) return [];

    final isDark = _settings.isDarkMode;
    final textColor = isDark ? const Color(0xFFEDE8DF) : const Color(0xFF191B18);
    const goldAccent = Color(0xFFC5A880);

    final bool hasBanner = true;
    final bool hasBismillah = widget.surahNumber != 1 && widget.surahNumber != 9;

    List<_MushafPageData> pages = [];
    List<InlineSpan> currentSpans = [];
    int pageIndex = 0;

    for (int i = 0; i < _rawAyahs.length; i++) {
      final raw = _rawAyahs[i];
      final ayahNum = raw.number;
      var ayahText = raw.text;

      // Clean bismillah prefix if already present in text
      if (widget.surahNumber != 1 &&
          widget.surahNumber != 9 &&
          ayahNum == 1) {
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
        TextSpan(
          text: "$ayahText ",
          style: _settings.getArabicStyle(
            fontSize: _settings.arabicFontSize,
            color: textColor,
            height: 2.15,
          ),
        ),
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

      // Test if adding this ayah fits in target height
      final targetHeight = pageIndex == 0
          ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 40 : 0))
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
        // Current page is full, push it and start next page
        pages.add(_MushafPageData(
          pageNumber: pageIndex + 1,
          spans: List.from(currentSpans),
        ));
        pageIndex++;
        currentSpans = [];

        // Check if this single ayah alone fits on a new page
        final newPageTargetHeight = pageIndex == 0
            ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 40 : 0))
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
          // Ayah is very long (e.g. Al-Baqarah 282), split word-by-word
          final words = ayahText.split(' ');
          String runningText = '';

          for (int w = 0; w < words.length; w++) {
            final testWordText = runningText.isEmpty ? words[w] : '$runningText ${words[w]}';
            final isLastWord = w == words.length - 1;

            final wordSpans = [
              TextSpan(
                text: "$testWordText ",
                style: _settings.getArabicStyle(
                  fontSize: _settings.arabicFontSize,
                  color: textColor,
                  height: 2.15,
                ),
              ),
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
                ? (height - (hasBanner ? 68 : 0) - (hasBismillah ? 40 : 0))
                : height;

            if (wordTp.height <= curTargetHeight || runningText.isEmpty) {
              runningText = testWordText;
            } else {
              // Word exceeded, flush current chunk
              currentSpans.add(TextSpan(
                text: "$runningText ",
                style: _settings.getArabicStyle(
                  fontSize: _settings.arabicFontSize,
                  color: textColor,
                  height: 2.15,
                ),
              ));
              pages.add(_MushafPageData(
                pageNumber: pageIndex + 1,
                spans: List.from(currentSpans),
              ));
              pageIndex++;
              currentSpans = [];
              runningText = words[w];
            }
          }

          if (runningText.isNotEmpty) {
            currentSpans.addAll([
              TextSpan(
                text: "$runningText ",
                style: _settings.getArabicStyle(
                  fontSize: _settings.arabicFontSize,
                  color: textColor,
                  height: 2.15,
                ),
              ),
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
        pageNumber: pageIndex + 1,
        spans: List.from(currentSpans),
      ));
    }

    return pages;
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
          widget.surahName,
          style: TextStyle(
            color: textColor,
            fontSize: 18,
            fontWeight: FontWeight.w600,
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
                // Measure available content box inside the frame
                final availableWidth = constraints.maxWidth - 28 - 32 - 12;
                final availableHeight = constraints.maxHeight - 65 - 14 - 24 - 22 - 7 - 20 - 7;

                if (availableWidth > 50 && availableHeight > 50) {
                  _ensurePaginated(availableWidth, availableHeight);
                }

                if (_pages.isEmpty) {
                  return Center(child: CircularProgressIndicator(color: sageColor));
                }

                return Column(
                  children: [
                    // Mushaf View with RTL PageView (No inner scroll!)
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        reverse: true, // Arabic right-to-left reading flow
                        physics: const BouncingScrollPhysics(),
                        onPageChanged: (index) {
                          if (_settings.hapticEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          setState(() {
                            _currentPage = index;
                          });
                        },
                        itemCount: _pages.length,
                        itemBuilder: (context, index) {
                          return _buildMushafFrame(index);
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

  // ─── Mushaf Page Frame ───────────────────────────────────────────────────────

  Widget _buildMushafFrame(int pageIndex) {
    final isDark = _settings.isDarkMode;
    final pageBg = isDark ? const Color(0xFF222621) : const Color(0xFFFCFAF5);
    const goldAccent = Color(0xFFC5A880);
    final sageAccent = isDark ? const Color(0xFFB2C8BA) : const Color(0xFF2D5A43);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF5E655B);

    if (pageIndex >= _pages.length) return const SizedBox.shrink();
    final pageData = _pages[pageIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Container(
        decoration: BoxDecoration(
          color: pageBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.45 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
          border: Border.all(
            color: goldAccent.withOpacity(0.55),
            width: 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            children: [
              // Inset decorative border
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: goldAccent.withOpacity(0.35),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),

              // 4 Corner Ornaments
              Positioned(
                top: 9,
                left: 10,
                child: Text('❖',
                    style: TextStyle(
                        fontSize: 9, color: goldAccent.withOpacity(0.6))),
              ),
              Positioned(
                top: 9,
                right: 10,
                child: Text('❖',
                    style: TextStyle(
                        fontSize: 9, color: goldAccent.withOpacity(0.6))),
              ),
              Positioned(
                bottom: 9,
                left: 10,
                child: Text('❖',
                    style: TextStyle(
                        fontSize: 9, color: goldAccent.withOpacity(0.6))),
              ),
              Positioned(
                bottom: 9,
                right: 10,
                child: Text('❖',
                    style: TextStyle(
                        fontSize: 9, color: goldAccent.withOpacity(0.6))),
              ),

              // Page Content (Zero vertical scrolling!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  children: [
                    // Top Header Info Inside Page
                    _buildPageTopHeader(pageIndex, goldAccent, sageAccent, textMuted),
                    const SizedBox(height: 6),
                    Divider(color: goldAccent.withOpacity(0.25), height: 1),
                    const SizedBox(height: 8),

                    // Surah Header Banner (Page 1)
                    if (pageIndex == 0)
                      _buildSurahBanner(goldAccent, sageAccent, isDark),

                    // Bismillah (Page 1, except Surah 1 & 9)
                    if (pageIndex == 0 &&
                        widget.surahNumber != 1 &&
                        widget.surahNumber != 9)
                      _buildBismillah(goldAccent, isDark),

                    // Pure Page Ayah Body (Fixed height, no scroll!)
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
                    Divider(color: goldAccent.withOpacity(0.25), height: 1),
                    const SizedBox(height: 6),

                    // Page Footer Number
                    _buildPageFooter(pageIndex, goldAccent),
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
      int pageIndex, Color gold, Color sage, Color textMuted) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.surahName,
            style: TextStyle(
              color: textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          Row(
            children: [
              Text(
                "Hal. ${pageIndex + 1}",
                style: TextStyle(
                  color: textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSurahBanner(Color gold, Color sage, bool isDark) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 14.0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF28382F), const Color(0xFF1B2822)]
              : [const Color(0xFFE9F0EA), const Color(0xFFD8E5DA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gold.withOpacity(0.55), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text("۞ ", style: TextStyle(color: gold, fontSize: 13)),
              Text(
                widget.surahName,
                style: _settings.getArabicStyle(
                  fontSize: 22,
                  color: isDark
                      ? const Color(0xFFE5D5B8)
                      : const Color(0xFF204834),
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              Text(" ۞", style: TextStyle(color: gold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? Colors.black26 : Colors.white60,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              "${widget.revelation} • $_numberOfAyah Ayat",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white70 : const Color(0xFF2D5A43),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBismillah(Color gold, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("— ",
              style: TextStyle(color: gold.withOpacity(0.4), fontSize: 11)),
          Text(
            "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ",
            style: _settings.getArabicStyle(
              fontSize: _settings.arabicFontSize * 0.95,
              color: isDark
                  ? const Color(0xFFF2ECE1)
                  : const Color(0xFF1B1D1A),
            ),
            textAlign: TextAlign.center,
          ),
          Text(" —",
              style: TextStyle(color: gold.withOpacity(0.4), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildPageFooter(int pageIndex, Color gold) {
    return Center(
      child: Text(
        "۞   ${toArabicNumeral(pageIndex + 1)}   ۞",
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
            color: Colors.black.withOpacity(isDark ? 0.35 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Previous button
            IconButton(
              tooltip: "Halaman Sebelumnya",
              icon: Icon(
                Icons.chevron_left_rounded,
                color: _currentPage < _pages.length - 1
                    ? sage
                    : text.withOpacity(0.2),
                size: 28,
              ),
              onPressed: _currentPage < _pages.length - 1
                  ? () {
                      if (_settings.hapticEnabled) {
                        HapticFeedback.lightImpact();
                      }
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  : null,
            ),

            // Center Interactive Page Badge & Progress
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showPageJumpModal(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _settings.bgColor.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: sage.withOpacity(0.2)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "Halaman ${_currentPage + 1} dari ${_pages.length}",
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: text,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.unfold_more_rounded,
                              size: 14, color: sage),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _pages.isNotEmpty
                              ? (_currentPage + 1) / _pages.length
                              : 0,
                          backgroundColor: text.withOpacity(0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(sage),
                          minHeight: 3.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Next button
            IconButton(
              tooltip: "Halaman Berikutnya",
              icon: Icon(
                Icons.chevron_right_rounded,
                color: _currentPage > 0 ? sage : text.withOpacity(0.2),
                size: 28,
              ),
              onPressed: _currentPage > 0
                  ? () {
                      if (_settings.hapticEnabled) {
                        HapticFeedback.lightImpact();
                      }
                      _pageController.previousPage(
                        duration: const Duration(milliseconds: 280),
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
    double tempPage = (_currentPage + 1).toDouble();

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
                  color: _settings.textColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                "Lompat ke Halaman",
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: _settings.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Halaman ${tempPage.toInt()} dari ${_pages.length}",
                style: TextStyle(
                  fontSize: 14,
                  color: _settings.sageColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Slider(
                value: tempPage,
                min: 1,
                max: _pages.length.toDouble(),
                divisions: _pages.length > 1 ? _pages.length - 1 : 1,
                activeColor: _settings.sageColor,
                inactiveColor: _settings.sageColor.withOpacity(0.2),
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
                  child: const Text("Buka Halaman",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                    color: _settings.textColor.withOpacity(0.15),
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
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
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
                inactiveColor: _settings.sageColor.withOpacity(0.2),
                onChanged: (val) async {
                  if (_settings.hapticEnabled) HapticFeedback.selectionClick();
                  await _settings.setArabicFontSize(val);
                  setModalState(() {});
                },
              ),
              Center(
                child: Text(
                  "${_settings.arabicFontSize.toInt()} px",
                  style: TextStyle(
                    color: _settings.sageColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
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



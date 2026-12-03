import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_settings.dart';
import 'main.dart';
import 'widget_service.dart';
import 'widgets/quran_assistive_touch.dart';
import 'widgets/share_ayah_sheet.dart';
import 'widgets/top_notification.dart';
import 'streak_service.dart';
import 'mushaf_page_view.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
import 'quick_access_service.dart';
import 'utils/quran_text_helper.dart';
import 'utils/auth_guard.dart';

String _cleanAyahText(String text) {
  int end = text.length;
  while (end > 0) {
    int code = text.codeUnitAt(end - 1);
    if (code == 0x0020) {
      end--;
    } else if ((code >= 0x06D6 && code <= 0x06EC) ||
        (code >= 0x08D0 && code <= 0x08DF)) {
      end--;
    } else {
      break;
    }
  }
  return text.substring(0, end);
}

Map<String, dynamic> _parseSurahJson(Map<String, String> params) {
  final data = json.decode(params['response']!);
  final surahData = data[params['surahNumber']!];
  final Map<String, dynamic> textMap = surahData['text'] ?? {};
  final Map<String, dynamic> translationMap =
      surahData['translations']?['id']?['text'] ?? {};
  final Map<String, dynamic> translationEnMap =
      surahData['translations']?['en']?['text'] ?? {};
  final String meaning =
      (surahData['translations']?['id']?['name'] ?? '').toString().trim();
  int numAyahs = int.tryParse(surahData['number_of_ayah'].toString()) ?? 0;
  List<Map<String, String>> parsedVerses = [];
  for (int i = 1; i <= numAyahs; i++) {
    String key = i.toString();
    final idTrans = (translationMap[key] ?? 'Terjemahan tidak tersedia').toString();
    final enTrans = (translationEnMap[key] ?? '').toString().trim();
    parsedVerses.add({
      'verseNumber': key,
      'arab': _cleanAyahText(textMap[key] ?? ''),
      'translation': idTrans,
      if (enTrans.isNotEmpty) 'translation_en': enTrans,
    });
  }
  return {
    'verses': parsedVerses,
    'meaning': meaning,
  };
}

class DetailSurahPage extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final String revelation;
  final int? initialAyah;

  const DetailSurahPage({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.revelation,
    this.initialAyah,
  });

  @override
  State<DetailSurahPage> createState() => _DetailSurahPageState();
}

class _DetailSurahPageState extends State<DetailSurahPage> {
  late int _currentSurahNumber;
  late String _currentSurahName;
  late String _currentRevelation;
  late final PageController _pageController;

  final Map<int, List<Map<String, String>>> _surahVersesCache = {};
  final Map<int, String> _surahMeaningCache = {};
  final Set<int> _loadingSurahs = {};
  final Map<int, ScrollController> _scrollControllers = {};
  static const double _shifterItemWidth = 108.0;
  int? _pendingInitialAyah;
  final GlobalKey _targetAyahKey = GlobalKey();

  List<dynamic> _allSurah = [];
  int _savedAyah = 0; // Ayah yang tersimpan di riwayat baca
  int _temporaryActiveAyah = 0; // Animasi klik sementara untuk tamu

  ScrollController _getScrollController(int surahNum) {
    return _scrollControllers.putIfAbsent(surahNum, () {
      final ctrl = ScrollController();
      ctrl.addListener(_onScroll);
      return ctrl;
    });
  }

  String _getSurahName(int surahNum) {
    if (surahNum == _currentSurahNumber) {
      return getIndonesianSurahName(surahNum, _currentSurahName);
    }
    if (_allSurah.isNotEmpty && surahNum >= 1 && surahNum <= _allSurah.length) {
      return getIndonesianSurahName(
        surahNum,
        _allSurah[surahNum - 1]['name']?.toString() ?? 'Surah $surahNum',
      );
    }
    return getIndonesianSurahName(surahNum, 'Surah $surahNum');
  }

  String _getSurahRevelation(int surahNum) {
    if (surahNum == _currentSurahNumber) return _currentRevelation;
    if (_allSurah.isNotEmpty && surahNum >= 1 && surahNum <= _allSurah.length) {
      return _allSurah[surahNum - 1]['revelation'] ?? '';
    }
    return '';
  }

  int _getTotalVerses(int surahNum) {
    if (_surahVersesCache.containsKey(surahNum)) {
      return _surahVersesCache[surahNum]!.length;
    }
    if (_allSurah.isNotEmpty && surahNum >= 1 && surahNum <= _allSurah.length) {
      final s = _allSurah[surahNum - 1];
      return (s['numberOfAyahs'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<void> _loadSavedLastRead() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final lastRead = doc.data()?['last_read_surah'];
          if (lastRead != null &&
              lastRead['number'] == _currentSurahNumber &&
              mounted) {
            setState(() {
              _savedAyah =
                  int.tryParse(lastRead['ayah']?.toString() ?? '0') ?? 0;
            });
          }
        }
      } catch (_) {}
    }
  }

  Color get sageColor => AppSettings().sageColor;
  Color get surface => AppSettings().surfaceColor;
  Color get bg => AppSettings().bgColor;
  Color get textColor => AppSettings().textColor;

  final ScrollController _surahTabScrollController = ScrollController();

  final Map<int, List<int>> _sujudTilawahVerses = {
    7: [206],
    13: [15],
    16: [49],
    17: [107],
    19: [58],
    22: [18, 77],
    25: [60],
    27: [25],
    32: [15],
    38: [24],
    41: [37],
    53: [62],
    84: [21],
    96: [19],
  };

  bool _isSujudTilawah(int surah, int ayah) {
    return _sujudTilawahVerses[surah]?.contains(ayah) ?? false;
  }

  void _showSujudTilawahDialog(BuildContext context) {
    bool showLatinAndTranslation = false;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: bg,
              title: Text('Doa Sujud Tilawah',
                  style: TextStyle(color: sageColor, fontWeight: FontWeight.bold, fontSize: 18)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "سَجَدَ وَجْهِي لِلَّذِي خَلَقَهُ وَشَقَّ سَمْعَهُ وَبَصَرَهُ بِحَوْلِهِ وَقُوَّتِهِ",
                      textAlign: TextAlign.center,
                      style: AppSettings().getArabicStyle(
                        fontSize: 24,
                        color: textColor,
                        height: 1.9,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tampilkan Latin & Arti',
                            style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 14)),
                        Switch(
                          value: showLatinAndTranslation,
                          onChanged: (val) {
                            setState(() {
                              showLatinAndTranslation = val;
                            });
                          },
                          activeColor: bg,
                          activeTrackColor: sageColor,
                          inactiveThumbColor: textColor.withOpacity(0.54),
                          inactiveTrackColor: surface,
                        ),
                      ],
                    ),
                    if (showLatinAndTranslation) ...[
                      const SizedBox(height: 16),
                      Text(
                        "Sajada wajhī lilladhī khalaqahu wa shaqqa sam'ahu wa baṣarahu biḥawlihi wa quwwatih.",
                        style: TextStyle(
                            fontSize: 14, color: sageColor, fontStyle: FontStyle.italic),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Wajahku sujud kepada Dzat yang telah menciptakannya dan membentuknya dengan sangat bagus, lalu Ia menciptakan pendengaran dan penglihatannya dengan segala daya dan kekuatan-Nya.",
                        style: TextStyle(fontSize: 14, color: textColor.withOpacity(0.7)),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Tutup', style: TextStyle(color: sageColor)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _currentSurahNumber = widget.surahNumber;
    _currentSurahName =
        getIndonesianSurahName(widget.surahNumber, widget.surahName);
    _currentRevelation = widget.revelation;
    _pageController = PageController(initialPage: widget.surahNumber - 1);
    if (widget.initialAyah != null && widget.initialAyah! > 1) {
      _pendingInitialAyah = widget.initialAyah;
      _temporaryActiveAyah = widget.initialAyah!;
    }

    AppSettings().addListener(_onSettingsChange);
    _loadSurahVerses(_currentSurahNumber);
    _loadAllSurah();
    _loadSavedLastRead();
  }

  void _onSettingsChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppSettings().removeListener(_onSettingsChange);
    _pageController.dispose();
    _surahTabScrollController.dispose();
    for (final ctrl in _scrollControllers.values) {
      ctrl.removeListener(_onScroll);
      ctrl.dispose();
    }
    super.dispose();
  }

  void _onScroll() {
    final scrollCtrl = _getScrollController(_currentSurahNumber);
    if (scrollCtrl.hasClients &&
        scrollCtrl.position.maxScrollExtent > 0 &&
        scrollCtrl.position.pixels >=
            scrollCtrl.position.maxScrollExtent - 80) {
      StreakService().recordActivity('quran');
    }
  }

  void _scrollToActiveSurahTab({bool jump = false}) {
    if (!_surahTabScrollController.hasClients || _allSurah.isEmpty) return;
    final idx = (_currentSurahNumber - 1).clamp(0, _allSurah.length - 1);
    final targetOffset = (idx * _shifterItemWidth)
        .clamp(0.0, _surahTabScrollController.position.maxScrollExtent);
    if (jump) {
      _surahTabScrollController.jumpTo(targetOffset);
    } else {
      _surahTabScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onPageChanged(int index) {
    final surahNum = index + 1;
    if (AppSettings().hapticEnabled) {
      AppHaptics.selection();
    }
    setState(() {
      _currentSurahNumber = surahNum;
      if (_allSurah.isNotEmpty && index < _allSurah.length) {
        final s = _allSurah[index] as Map<String, dynamic>;
        _currentSurahName = getIndonesianSurahName(
          surahNum,
          s['name']?.toString() ?? 'Surah $surahNum',
        );
        _currentRevelation = s['revelation'] ?? '';
      }
      _savedAyah = 0;
      _temporaryActiveAyah = 0;
    });
    _loadSurahVerses(surahNum);
    _loadSavedLastRead();
    _scrollToActiveSurahTab();
  }

  Future<void> _loadAllSurah() async {
    try {
      final res = await rootBundle.loadString('assets/list_surah.json');
      if (mounted) {
        setState(() {
          _allSurah = json.decode(res);
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToActiveSurahTab(jump: true);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSurahVerses(int surahNum) async {
    if (_surahVersesCache.containsKey(surahNum) ||
        _loadingSurahs.contains(surahNum)) {
      return;
    }
    _loadingSurahs.add(surahNum);
    try {
      final String response =
          await rootBundle.loadString('assets/surah/$surahNum.json');

      final parsed = await compute(
        _parseSurahJson,
        {
          'response': response,
          'surahNumber': surahNum.toString(),
        },
      );
      final List<Map<String, String>> parsedVerses =
          (parsed['verses'] as List).cast<Map<String, String>>();
      final String meaning = (parsed['meaning'] ?? '').toString();

      if (mounted) {
        setState(() {
          _surahVersesCache[surahNum] = parsedVerses;
          if (meaning.isNotEmpty) {
            _surahMeaningCache[surahNum] = meaning;
          }
          _loadingSurahs.remove(surahNum);
        });
        if (surahNum == widget.surahNumber && _pendingInitialAyah != null) {
          final target = _pendingInitialAyah!;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _scrollToInitialAyah(surahNum, target);
            }
          });
        }
      }
    } catch (e) {
      debugPrint("Error reading surah $surahNum JSON: $e");
      if (mounted) {
        setState(() {
          _loadingSurahs.remove(surahNum);
        });
      }
    }
  }

  Future<bool> _saveLastRead(int ayahNumber,
      {int? surahNumber, String? surahName}) async {
    StreakService().recordActivity('quran');
    final sNum = surahNumber ?? _currentSurahNumber;
    final sName = surahName ?? _currentSurahName;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'last_read_surah': {
            'name': sName,
            'number': sNum,
            'ayah': ayahNumber,
          }
        }, SetOptions(merge: true));
        WidgetService.updateWidget(
          surahName: sName,
          surahNumber: sNum.toString(),
          ayahNumber: ayahNumber.toString(),
        );
        if (mounted) {
          setState(() {
            _savedAyah = ayahNumber;
          });
        }
        return true;
      } catch (e) {
        debugPrint("Error Save: $e");
      }
    }
    return false;
  }

  void _goToSurah(Map<String, dynamic> surah) {
    if (AppSettings().hapticEnabled) AppHaptics.light();
    final targetNum = surah['number'] as int? ?? 1;
    final targetIndex = targetNum - 1;
    if (_pageController.hasClients) {
      _pageController.jumpToPage(targetIndex);
    }
  }

  Future<void> _scrollToInitialAyah(int surahNum, int targetAyah) async {
    final verses = _surahVersesCache[surahNum];
    if (verses == null || verses.isEmpty || !mounted) return;
    final clamped = targetAyah.clamp(1, verses.length);
    final scrollCtrl = _getScrollController(surahNum);

    // Hitung rasio posisi berbobot berdasarkan panjang teks Arab + terjemahan
    double weightBefore = 0;
    double totalWeight = 0;
    for (int i = 0; i < verses.length; i++) {
      final w = (verses[i]['arab']?.length ?? 40) * 1.4 +
          (verses[i]['translation']?.length ?? 60) * 0.8 +
          80.0;
      if (i < clamped - 1) weightBefore += w;
      totalWeight += w;
    }
    final double ratio =
        totalWeight > 0 ? (weightBefore / totalWeight).clamp(0.0, 1.0) : 0.0;

    for (int attempt = 0; attempt < 8; attempt++) {
      if (!mounted) return;
      if (_targetAyahKey.currentContext != null) {
        await Scrollable.ensureVisible(
          _targetAyahKey.currentContext!,
          alignment: 0.08,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
        if (mounted) {
          setState(() {
            _temporaryActiveAyah = clamped;
            _pendingInitialAyah = null;
          });
        }
        return;
      }

      if (scrollCtrl.hasClients) {
        final maxExtent = scrollCtrl.position.maxScrollExtent;
        if (maxExtent > 0) {
          final targetOffset = (ratio * maxExtent).clamp(0.0, maxExtent);
          scrollCtrl.jumpTo(targetOffset);
        }
      }
      await Future.delayed(const Duration(milliseconds: 80));
    }
  }

  void _jumpToAyah(int targetAyah) {
    final verses = _surahVersesCache[_currentSurahNumber];
    if (verses == null || verses.isEmpty) return;
    final clamped = targetAyah.clamp(1, verses.length);

    final scrollCtrl = _getScrollController(_currentSurahNumber);
    if (scrollCtrl.hasClients) {
      final maxScroll = scrollCtrl.position.maxScrollExtent;
      final progress = (clamped - 1) / verses.length;
      final targetOffset = (progress * maxScroll).clamp(0.0, maxScroll);

      scrollCtrl.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    }
    showTopNotification(context, "$_currentSurahName Ayat $clamped");
  }

  void _showQuickDisplaySettings(BuildContext context) {
    final settings = AppSettings();
    showModalBottomSheet(
      context: context,
      backgroundColor: bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: settings,
          builder: (context, _) {
            return SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: textColor.withOpacity(0.24),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: sageColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.display_settings_rounded,
                              color: sageColor, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          "Pengaturan Tampilan Cepat",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Slider Ukuran Font
                    Text(
                        "Ukuran Font Arab: ${settings.arabicFontSize.toInt()}px",
                        style: TextStyle(
                            color: textColor.withOpacity(0.6), fontSize: 13)),
                    Slider(
                      value: settings.arabicFontSize,
                      min: 20,
                      max: 40,
                      divisions: 4,
                      activeColor: sageColor,
                      inactiveColor: sageColor.withOpacity(0.2),
                      onChanged: (val) async {
                        if (settings.hapticEnabled) {
                          AppHaptics.selection();
                        }
                        await settings.setArabicFontSize(val);
                      },
                    ),

                    const SizedBox(height: 12),

                    // Pilihan Font Arab
                    Text("Jenis Font Arab",
                        style: TextStyle(
                            color: textColor.withOpacity(0.6), fontSize: 13)),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: AppSettings.arabicFontOptions.map((f) {
                          final isSelected = settings.arabicFontFamily == f.key;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f.name),
                              selected: isSelected,
                              selectedColor: sageColor.withOpacity(0.25),
                              backgroundColor: surface,
                              labelStyle: TextStyle(
                                color: isSelected ? sageColor : textColor.withOpacity(0.7),
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 12,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? sageColor
                                    : textColor.withOpacity(0.08),
                              ),
                              onSelected: (_) async {
                                if (settings.hapticEnabled) {
                                  AppHaptics.selection();
                                }
                                await settings.setArabicFontFamily(f.key);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 1. Toggle Terjemahan
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Tampilkan Terjemahan",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Switch(
                            value: settings.showTranslation,
                            activeColor: sageColor,
                            onChanged: (val) async {
                              await settings.setShowTranslation(val);
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      color: textColor.withValues(alpha: 0.08),
                      height: 1,
                    ),

                    // 2. Toggle Teks Latin
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Tampilkan Teks Latin",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Switch(
                            value: settings.showLatin,
                            activeColor: sageColor,
                            onChanged: (val) async {
                              await settings.setShowLatin(val);
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      color: textColor.withValues(alpha: 0.08),
                      height: 1,
                    ),

                    // 3. Toggle Tajwid Berwarna
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Tajwid Berwarna",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Switch(
                            value: settings.showTajwid,
                            activeColor: sageColor,
                            onChanged: (val) async {
                              await settings.setShowTajwid(val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAyahActionSheet(BuildContext context, Map<String, String> verse,
      {int? surahNumber, String? surahName, String? revelation}) {
    if (AppSettings().hapticEnabled) AppHaptics.selection();
    final verseNumber = verse['verseNumber']!;
    final arabText = verse['arab'] ?? '';
    final translationText = verse['translation'] ?? '';
    final quickAccess = QuickAccessService();
    final sNum = surahNumber ?? _currentSurahNumber;
    final sName = surahName ?? _currentSurahName;
    final sRev = revelation ?? _currentRevelation;
    final surahId = 'surah_$sNum';
    final ayahNum = int.tryParse(verseNumber) ?? 1;
    final isBookmarked = (_currentSurahNumber == sNum) &&
        (_savedAyah == ayahNum || _temporaryActiveAyah == ayahNum);

    showModalBottomSheet(
      context: context,
      backgroundColor: bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: quickAccess,
          builder: (ctx, _) {
            final isPinned = quickAccess.hasItem(surahId);

            return SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: textColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Ayat $verseNumber",
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "$sName • $sRev",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textColor.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded,
                              color: textColor.withValues(alpha: 0.6)),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Option 1: Bookmark / Terakhir Dibaca
                    _buildAyahMenuTile(
                      icon: isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      iconColor: sageColor,
                      title: isBookmarked ? "Terakhir Dibaca" : "Tandai Terakhir Dibaca",
                      subtitle: isBookmarked
                          ? "Tersimpan sebagai bacaan terakhir"
                          : "Simpan progres baca di ayat ini",
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        if (AppSettings().hapticEnabled) {
                          AppHaptics.light();
                        }
                        final user = FirebaseAuth.instance.currentUser;
                        final isGuest = user == null || user.isAnonymous;

                        if (isGuest) {
                          setState(() {
                            _temporaryActiveAyah = ayahNum;
                          });
                          showTopNotification(context, "login dulu ya",
                              bgColor: Colors.orangeAccent);
                          await Future.delayed(
                              const Duration(milliseconds: 650));
                          if (mounted) {
                            setState(() {
                              if (_temporaryActiveAyah == ayahNum) {
                                _temporaryActiveAyah = 0;
                              }
                            });
                          }
                        } else {
                          bool saved = await _saveLastRead(ayahNum,
                              surahNumber: sNum, surahName: sName);
                          if (mounted) {
                            if (saved) {
                              showTopNotification(context,
                                  "Tersimpan: $sName Ayat $verseNumber");
                            } else {
                              showTopNotification(
                                  context, "login dulu ya",
                                  bgColor: Colors.orangeAccent);
                            }
                          }
                        }
                      },
                    ),
                    Divider(color: textColor.withValues(alpha: 0.08), height: 1),

                    // Option 2: Quick Access
                    _buildAyahMenuTile(
                      icon: isPinned
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      iconColor: sageColor,
                      title: "Akses Cepat",
                      subtitle: isPinned
                          ? "Disematkan • Ketuk untuk lepas"
                          : "Tambah ke Akses Cepat",
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        if (!AuthGuard.requireLogin(context)) return;

                        if (isPinned) {
                          await quickAccess.removeItem(surahId);
                          if (context.mounted) {
                            showTopNotification(
                                context, "$sName dilepas dari Akses Cepat");
                          }
                        } else {
                          await quickAccess.addItem(QuickAccessItem(
                            id: surahId,
                            title: sName,
                            type: 'surah',
                            data: {
                              'number': sNum,
                              'name': sName,
                              'revelation': sRev,
                            },
                          ));
                          if (context.mounted) {
                            showTopNotification(context,
                                "$sName ditambahkan ke Akses Cepat!");
                          }
                        }
                      },
                    ),
                    Divider(color: textColor.withValues(alpha: 0.08), height: 1),

                    // Option 3: Putar Audio (Mode Murottal)
                    _buildAyahMenuTile(
                      icon: Icons.play_circle_fill_rounded,
                      iconColor: sageColor,
                      title: "Murottal",
                      subtitle: "Putar murottal dari ayat ini",
                      onTap: () {
                        Navigator.pop(sheetContext);
                        if (AppSettings().hapticEnabled) {
                          AppHaptics.light();
                        }
                        MurottalAudioService().playSurah(
                          surahNumber: sNum,
                          surahName: sName,
                          initialAyah: int.parse(verseNumber),
                        );
                        Navigator.push(
                          context,
                          PageRouteBuilder(
                            pageBuilder: (_, __, ___) =>
                                const MurottalPlayerView(),
                            transitionsBuilder: (_, animation, __, child) {
                              return SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.0, 1.0),
                                  end: Offset.zero,
                                ).animate(CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutCubic,
                                )),
                                child: child,
                              );
                            },
                            transitionDuration:
                                const Duration(milliseconds: 320),
                          ),
                        );
                      },
                    ),
                    Divider(color: textColor.withValues(alpha: 0.08), height: 1),

                    // Option 4: Bagikan Ayat
                    _buildAyahMenuTile(
                      icon: Icons.share_rounded,
                      iconColor: sageColor,
                      title: "Bagikan Ayat",
                      subtitle: "Bagikan sebagai gambar atau teks",
                      onTap: () {
                        Navigator.pop(sheetContext);
                        if (AppSettings().hapticEnabled) {
                          AppHaptics.light();
                        }
                        ShareAyahSheet.show(
                          context,
                          surahNumber: sNum,
                          surahName: sName,
                          revelation: sRev,
                          verseNumber: verseNumber,
                          arabText: arabText,
                          translationText: translationText,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAyahMenuTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: textColor.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahShifter(ColorScheme colorScheme) {
    if (_allSurah.isEmpty) {
      return Center(
        child: Text(
          _currentSurahName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final sidePadding =
            ((constraints.maxWidth - _shifterItemWidth) / 2).clamp(0.0, 200.0);

        return ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0.0, 0.14, 0.86, 1.0],
          ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: ListView.builder(
            controller: _surahTabScrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: sidePadding),
            itemExtent: _shifterItemWidth,
            itemCount: _allSurah.length,
            itemBuilder: (context, index) {
              final surah = _allSurah[index] as Map<String, dynamic>;
              final num = surah['number'] as int? ?? (index + 1);
              final isSelected = num == _currentSurahNumber;
              final displayName = getIndonesianSurahName(
                num,
                surah['name']?.toString() ?? '',
              );

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!isSelected) {
                    if (AppSettings().hapticEnabled) {
                      AppHaptics.selection();
                    }
                    final targetPage = num - 1;
                    if (_pageController.hasClients) {
                      _pageController.animateToPage(
                        targetPage,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  }
                },
                child: Center(
                  child: AnimatedScale(
                    scale: isSelected ? 1.08 : 0.88,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: isSelected ? 1.0 : 0.45,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        style: TextStyle(
                          fontSize: isSelected ? 15.5 : 13.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          letterSpacing: isSelected ? -0.2 : 0.0,
                          color: isSelected
                              ? textColor
                              : colorScheme.onSurfaceVariant,
                        ),
                        child: Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final arabFontSize = settings.arabicFontSize;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        backgroundColor: bg,
        foregroundColor: textColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: SizedBox(
          height: kToolbarHeight,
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
                  if (settings.hapticEnabled) AppHaptics.light();
                  Navigator.pop(context);
                },
              ),
              Expanded(
                child: _buildSurahShifter(colorScheme),
              ),
              IconButton(
                tooltip: 'Mode Mushaf (Buku)',
                icon: Icon(Icons.menu_book_rounded, color: textColor),
                onPressed: () {
                  if (settings.hapticEnabled) AppHaptics.light();
                  Navigator.pushReplacement(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (context, animation, secondaryAnimation) =>
                          MushafPageView(
                        surahNumber: _currentSurahNumber,
                        surahName: _currentSurahName,
                        revelation: _currentRevelation,
                      ),
                      transitionDuration: const Duration(milliseconds: 150),
                      transitionsBuilder:
                          (context, animation, secondaryAnimation, child) {
                        return FadeTransition(opacity: animation, child: child);
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: colorScheme.outlineVariant.withValues(alpha: 0.2),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // ── Konten Ayat (PageView Swipe Horizontal Antar-Surah) ──────
              PageView.builder(
                controller: _pageController,
                itemCount: 114,
                allowImplicitScrolling: false,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, pageIndex) {
                  final surahNum = pageIndex + 1;
                  final verses = _surahVersesCache[surahNum];

                  if (verses == null) {
                    _loadSurahVerses(surahNum);
                    return Center(
                      child: CircularProgressIndicator(color: sageColor),
                    );
                  }

                  final hasBismillah = surahNum != 1 && surahNum != 9;
                  final scrollCtrl = _getScrollController(surahNum);
                  final revelation = _getSurahRevelation(surahNum);
                  final ayahCount = _getTotalVerses(surahNum);
                  final meaning = _surahMeaningCache[surahNum] ?? '';
                  final metaLine = [
                    if (revelation.isNotEmpty) revelation,
                    '$ayahCount Ayat',
                    if (meaning.isNotEmpty) meaning,
                  ].join(' • ');

                  return ListView.builder(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.only(bottom: 110, top: 8),
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    cacheExtent: 600,
                    itemCount: verses.length + 1,
                    itemBuilder: (context, index) {
                      // Item 0: Keterangan surah satu baris polos (ikut tergulung saat scroll) + Basmalah
                      if (index == 0) {
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            8,
                            20,
                            hasBismillah ? 18 : 12,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                metaLine,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.65),
                                ),
                              ),
                              if (hasBismillah) ...[
                                const SizedBox(height: 16),
                                Text(
                                  "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيم",
                                  textAlign: TextAlign.center,
                                  style: settings.getArabicStyle(
                                    fontSize: 26,
                                    color: sageColor,
                                    height: 2.0,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }

                      final verseIndex = index - 1;
                      final verse = verses[verseIndex];
                      final verseNumber = verse['verseNumber']!;
                      final ayahNum = int.parse(verseNumber);
                      final isBookmarked = (_currentSurahNumber == surahNum) &&
                          (_savedAyah == ayahNum ||
                              _temporaryActiveAyah == ayahNum);

                      final isTargetScrollAyah =
                          surahNum == widget.surahNumber &&
                              _pendingInitialAyah == ayahNum;

                      return RepaintBoundary(
                        key: isTargetScrollAyah ? _targetAyahKey : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  _showAyahActionSheet(
                                    context,
                                    verse,
                                    surahNumber: surahNum,
                                    surahName: _getSurahName(surahNum),
                                    revelation: _getSurahRevelation(surahNum),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 16, horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: isBookmarked
                                        ? colorScheme.primary
                                                  .withValues(alpha: 0.08)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            // 1. Teks Arab Lebar Penuh dengan Nomor Ayat Inline
                                            Directionality(
                                              textDirection: TextDirection.rtl,
                                              child: settings.showTajwid
                                                  ? Text.rich(
                                                      TextSpan(
                                                        children: [
                                                          TajweedHighlighter
                                                              .highlight(
                                                            verse['arab']!,
                                                            baseStyle: settings
                                                                .getArabicStyle(
                                                              fontSize:
                                                                  arabFontSize,
                                                              color: textColor,
                                                              height: 2.1,
                                                            ),
                                                            context: context,
                                                          ),
                                                          buildAyahEndMarkerSpan(
                                                            ayahNumber: ayahNum,
                                                            arabicFontSize:
                                                                arabFontSize,
                                                            accentColor:
                                                                colorScheme
                                                                    .primary,
                                                          ),
                                                        ],
                                                      ),
                                                      textAlign:
                                                          TextAlign.right,
                                                    )
                                                  : Text.rich(
                                                      TextSpan(
                                                        children: [
                                                          TextSpan(
                                                            text:
                                                                verse['arab']!,
                                                            style: settings
                                                                .getArabicStyle(
                                                              fontSize:
                                                                  arabFontSize,
                                                              color: textColor,
                                                              height: 2.1,
                                                            ),
                                                          ),
                                                          buildAyahEndMarkerSpan(
                                                            ayahNumber: ayahNum,
                                                            arabicFontSize:
                                                                arabFontSize,
                                                            accentColor:
                                                                colorScheme
                                                                    .primary,
                                                          ),
                                                        ],
                                                      ),
                                                      textAlign:
                                                          TextAlign.right,
                                                    ),
                                            ),

                                            // Indikator Sujud Tilawah (jika ada)
                                            if (_isSujudTilawah(
                                                surahNum, ayahNum)) ...[
                                              const SizedBox(height: 8),
                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child: InkWell(
                                                  onTap: () {
                                                    if (AppSettings()
                                                        .hapticEnabled) {
                                                      HapticFeedback
                                                          .lightImpact();
                                                    }
                                                    _showSujudTilawahDialog(
                                                        context);
                                                  },
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: colorScheme.primary
                                                          .withValues(
                                                              alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              999),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                            Icons
                                                                .accessibility_new_rounded,
                                                            color: colorScheme
                                                                .primary,
                                                            size: 14),
                                                        const SizedBox(
                                                            width: 4),
                                                        Text(
                                                          'Sujud Tilawah',
                                                          style: TextStyle(
                                                            color: colorScheme
                                                                .primary,
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],

                                            // 2. Teks Latin (Transliterasi)
                                            if (settings.showLatin) ...[
                                              const SizedBox(height: 12),
                                              Text(
                                                QuranTransliterator.toLatin(
                                                    verse['arab']!),
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  color: sageColor,
                                                  fontStyle: FontStyle.italic,
                                                  fontWeight: FontWeight.w500,
                                                  height: 1.5,
                                                ),
                                              ),
                                            ],

                                            // 3. Terjemahan
                                            if (settings.showTranslation) ...[
                                              const SizedBox(height: 8),
                                              Text(
                                                verse['translation']!,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: settings.isDarkMode
                                                      ? Colors.white70
                                                      : const Color(
                                                          0xFF333830),
                                                  fontWeight: FontWeight.w400,
                                                  height: 1.55,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    Divider(
                                      color: settings.isDarkMode
                                          ? Colors.white10
                                          : const Color(0xFFE8E7E0),
                                      height: 1,
                                      thickness: 1,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),

              // ── Assistive Touch Floating Overlay ──────────────────────
              QuranAssistiveTouch(
                availableHeight: constraints.maxHeight,
                scrollController: _getScrollController(_currentSurahNumber),
                surahNumber: _currentSurahNumber,
                surahName: _currentSurahName,
                revelation: _currentRevelation,
                totalVerses: _getTotalVerses(_currentSurahNumber),
                allSurahList: _allSurah,
                onJumpToAyah: _jumpToAyah,
                onJumpToSurah: (surah) => _goToSurah(surah),
                onOpenDisplaySettings: () =>
                    _showQuickDisplaySettings(context),
              ),
            ],
          );
        },
      ),
    );
  }
}

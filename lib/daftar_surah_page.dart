// lib/daftar_surah_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_settings.dart';
import 'detail_surah_page.dart';
import 'main.dart';
import 'utils/search_helper.dart';

// Peta nama Arab 114 surah
const List<String> _arabicNames = [
  'الْفَاتِحَة',
  'الْبَقَرَة',
  'آلِ عِمْرَان',
  'النِّسَاء',
  'الْمَائِدَة',
  'الْأَنْعَام',
  'الْأَعْرَاف',
  'الْأَنْفَال',
  'التَّوْبَة',
  'يُونُس',
  'هُود',
  'يُوسُف',
  'الرَّعْد',
  'إِبْرَاهِيم',
  'الْحِجْر',
  'النَّحْل',
  'الْإِسْرَاء',
  'الْكَهْف',
  'مَرْيَم',
  'طه',
  'الْأَنْبِيَاء',
  'الْحَج',
  'الْمُؤْمِنُون',
  'النُّور',
  'الْفُرْقَان',
  'الشُّعَرَاء',
  'النَّمْل',
  'الْقَصَص',
  'الْعَنْكَبُوت',
  'الرُّوم',
  'لُقْمَان',
  'السَّجْدَة',
  'الْأَحْزَاب',
  'سَبَأ',
  'فَاطِر',
  'يس',
  'الصَّافَّات',
  'ص',
  'الزُّمَر',
  'غَافِر',
  'فُصِّلَت',
  'الشُّورَى',
  'الزُّخْرُف',
  'الدُّخَان',
  'الْجَاثِيَة',
  'الْأَحْقَاف',
  'مُحَمَّد',
  'الْفَتْح',
  'الْحُجُرَات',
  'ق',
  'الذَّارِيَات',
  'الطُّور',
  'النَّجْم',
  'الْقَمَر',
  'الرَّحْمن',
  'الْوَاقِعَة',
  'الْحَدِيد',
  'الْمُجَادَلَة',
  'الْحَشْر',
  'الْمُمْتَحَنَة',
  'الصَّف',
  'الْجُمُعَة',
  'الْمُنَافِقُون',
  'التَّغَابُن',
  'الطَّلَاق',
  'التَّحْرِيم',
  'الْمُلْك',
  'الْقَلَم',
  'الْحَاقَّة',
  'الْمَعَارِج',
  'نُوح',
  'الْجِن',
  'الْمُزَّمِّل',
  'الْمُدَّثِّر',
  'الْقِيَامَة',
  'الْإِنسَان',
  'الْمُرْسَلَات',
  'النَّبَأ',
  'النَّازِعَات',
  'عَبَسَ',
  'التَّكْوِير',
  'الْإِنفِطَار',
  'الْمُطَفِّفِين',
  'الْإِنشِقَاق',
  'الْبُرُوج',
  'الطَّارِق',
  'الْأَعْلَى',
  'الْغَاشِيَة',
  'الْفَجْر',
  'الْبَلَد',
  'الشَّمْس',
  'اللَّيْل',
  'الضُّحَى',
  'الشَّرْح',
  'التِّين',
  'الْعَلَق',
  'الْقَدْر',
  'الْبَيِّنَة',
  'الزَّلْزَلَة',
  'الْعَادِيَات',
  'الْقَارِعَة',
  'التَّكَاثُر',
  'الْعَصْر',
  'الْهُمَزَة',
  'الْفِيل',
  'قُرَيْش',
  'الْمَاعُون',
  'الْكَوْثَر',
  'الْكَافِرُون',
  'النَّصْر',
  'الْمَسَد',
  'الْإِخْلَاص',
  'الْفَلَق',
  'النَّاس',
];

class DaftarSurahPage extends StatefulWidget {
  const DaftarSurahPage({super.key});

  @override
  State<DaftarSurahPage> createState() => _DaftarSurahPageState();
}

class _DaftarSurahPageState extends State<DaftarSurahPage> {
  List _allSurah = [];
  List _filteredSurah = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/list_surah.json');
      final data = json.decode(response);
      if (mounted) {
        setState(() {
          _allSurah = data;
          _filteredSurah = _allSurah;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error reading list_surah JSON: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterSurah(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          if (query.isEmpty) {
            _filteredSurah = _allSurah;
          } else {
            _filteredSurah = _allSurah.where((surah) {
              final surahNumber =
                  int.tryParse(surah['number'].toString()) ?? 0;
              final surahName = surah['name'].toString();
              return SearchHelper.matchesSurah(
                query,
                surahNumber: surahNumber,
                surahName: surahName,
              );
            }).toList();
          }
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    readJson();
    _searchController.addListener(() => _filterSurah(_searchController.text));
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final bg = bgColor;
    final surface = surfaceColor;
    final text = textColor;
    final sage = sageColor;
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text('Daftar Surah',
            style: TextStyle(fontWeight: FontWeight.w600, color: text)),
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
            child: Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(30.0),
                border: Border.all(
                  color: isDark ? Colors.transparent : const Color(0xFFE2E0D8),
                ),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  filled: false,
                  hintText: 'Cari surah atau nomor...',
                  hintStyle: TextStyle(
                    color: isDark ? Colors.white38 : const Color(0xFF7A7F75),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: isDark ? Colors.white38 : sage,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            color: isDark ? Colors.white54 : const Color(0xFF7A7F75),
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _filterSurah('');
                          })
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                ),
              ),
            ),
          ).animate().fadeIn(duration: 300.ms),

          const SizedBox(height: 4),

          // Daftar Surah
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: sage))
                : _filteredSurah.isEmpty
                    ? Center(
                        child: Text('Surah tidak ditemukan',
                            style: TextStyle(
                              color: isDark ? Colors.white54 : const Color(0xFF7A7F75),
                            )))
                    : ListView.separated(
                        itemCount: _filteredSurah.length,
                        itemBuilder: (context, index) {
                          final surah = _filteredSurah[index];
                          final num = (surah['number'] as int?) ?? 1;
                          final arabicName = num >= 1 && num <= 114
                              ? _arabicNames[num - 1]
                              : '';

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 6),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? sage.withOpacity(0.12)
                                    : const Color(0xFFEAF4EE),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.transparent
                                      : const Color(0xFFD2E5DA),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  num.toString(),
                                  style: TextStyle(
                                      color: sage,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            title: Text(
                              surah['name'],
                              style: TextStyle(
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${surah["revelation"]} • ${surah["numberOfAyahs"]} Ayat',
                              style: TextStyle(
                                  color: isDark
                                      ? Colors.white54
                                      : const Color(0xFF5A5F56),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500),
                            ),
                            // Nama Arab di kanan
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (arabicName.isNotEmpty)
                                  Text(
                                    arabicName,
                                    style: _settings.getArabicStyle(
                                      fontSize: 20,
                                      color: sage,
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  color: isDark
                                      ? Colors.white24
                                      : const Color(0xFFC4C2B8),
                                  size: 13,
                                ),
                              ],
                            ),
                            onTap: () {
                              if (_settings.hapticEnabled) {
                                HapticFeedback.lightImpact();
                              }
                              Navigator.push(
                                context,
                                buildSlideRoute(DetailSurahPage(
                                  surahNumber: num,
                                  surahName: surah['name'],
                                  revelation: surah['revelation'] ?? '',
                                )),
                              );
                            },
                          );
                        },
                        separatorBuilder: (context, index) => Divider(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFE8E7E0),
                          height: 1,
                          indent: 80,
                          endIndent: 20,
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

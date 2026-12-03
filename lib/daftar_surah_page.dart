import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_settings.dart';
import 'detail_surah_page.dart';
import 'main.dart';
import 'quick_access_service.dart';
import 'utils/quran_text_helper.dart';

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
  final QuickAccessService _quickAccess = QuickAccessService();
  Map<String, dynamic>? _lastReadData;
  int _selectedTabIndex = 0; // 0 = Surah, 1 = Tersimpan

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

  Future<void> _loadLastRead() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists && mounted) {
          final lr = doc.data()?['last_read_surah'];
          if (lr is Map<String, dynamic>) {
            setState(() {
              _lastReadData = lr;
            });
          }
        }
      } catch (_) {}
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
              return matchesSurahQuery(surahNumber, surahName, query);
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
    _quickAccess.addListener(_onSettingsChange);
    readJson();
    _loadLastRead();
    _searchController.addListener(() => _filterSurah(_searchController.text));
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onSettingsChange);
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final lastSurahNum =
        int.tryParse(_lastReadData?['number']?.toString() ?? '1') ?? 1;
    final lastSurahName = getIndonesianSurahName(
      lastSurahNum,
      _lastReadData?['name']?.toString() ?? 'Al-Fatihah',
    );
    final lastAyahNum =
        int.tryParse(_lastReadData?['ayah']?.toString() ?? '1') ?? 1;

    final savedSurahs = _quickAccess.items
        .where((i) => i.type == 'surah')
        .toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header & Search Bar (Back Button + Pill Search Field) ────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colorScheme.onSurface,
                      size: 24,
                    ),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () {
                      if (_settings.hapticEnabled) AppHaptics.light();
                      Navigator.pop(context);
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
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
                            color: colorScheme.onSurfaceVariant,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              cursorColor: colorScheme.primary,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Cari nama atau nomor surat...',
                                hintStyle: TextStyle(
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.7),
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchController.clear();
                                _filterSurah('');
                              },
                              child: Icon(
                                Icons.close_rounded,
                                color: colorScheme.onSurfaceVariant,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Bagian Atas: Kartu "Terakhir Baca" & Tab Filter Minimalis ───
            if (_searchController.text.isEmpty) ...[
              // Kartu Ringkas "Terakhir Baca"
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "TERAKHIR DIBACA",
                              style: TextStyle(
                                color: colorScheme.onPrimary
                                    .withValues(alpha: 0.72),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              lastSurahName,
                              style: TextStyle(
                                color: colorScheme.onPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Ayat $lastAyahNum",
                              style: TextStyle(
                                color: colorScheme.onPrimary
                                    .withValues(alpha: 0.85),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          if (_settings.hapticEnabled) {
                            AppHaptics.light();
                          }
                          final surah = _allSurah.firstWhere(
                            (s) => s['number'] == lastSurahNum,
                            orElse: () => {
                              'number': lastSurahNum,
                              'name': lastSurahName,
                              'revelation': '',
                            },
                          );
                          Navigator.push(
                            context,
                            buildParallaxSlideRoute(DetailSurahPage(
                              surahNumber: lastSurahNum,
                              surahName: lastSurahName,
                              revelation: surah['revelation'] ?? '',
                            )),
                          );
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            color: colorScheme.onPrimary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            "Lanjut",
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tab Filter Minimalis (Surah | Tersimpan)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () {
                        if (_settings.hapticEnabled) {
                          AppHaptics.light();
                        }
                        setState(() => _selectedTabIndex = 0);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 4),
                        decoration: BoxDecoration(
                          border: _selectedTabIndex == 0
                              ? Border(
                                  bottom: BorderSide(
                                    color: colorScheme.primary,
                                    width: 2.5,
                                  ),
                                )
                              : null,
                        ),
                        child: Text(
                          "Surah",
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: _selectedTabIndex == 0
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _selectedTabIndex == 0
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    InkWell(
                      onTap: () {
                        if (_settings.hapticEnabled) {
                          AppHaptics.light();
                        }
                        setState(() => _selectedTabIndex = 1);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 4),
                        decoration: BoxDecoration(
                          border: _selectedTabIndex == 1
                              ? Border(
                                  bottom: BorderSide(
                                    color: colorScheme.primary,
                                    width: 2.5,
                                  ),
                                )
                              : null,
                        ),
                        child: Text(
                          "Tersimpan",
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: _selectedTabIndex == 1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _selectedTabIndex == 1
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Divider(
                height: 1,
                thickness: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
            ],

            // ── Daftar Surah ─────────────────────────────────────────────────
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                          color: colorScheme.primary))
                  : _selectedTabIndex == 1 && _searchController.text.isEmpty
                      ? savedSurahs.isEmpty
                          ? Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 40),
                                child: Text(
                                  'Belum ada surah yang disimpan',
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: savedSurahs.length,
                              itemBuilder: (context, index) {
                                final item = savedSurahs[index];
                                final num = (item.data['number'] as int?) ?? 1;
                                final displayName =
                                    getIndonesianSurahName(num, item.title);
                                final arabicName = num >= 1 && num <= 114
                                    ? _arabicNames[num - 1]
                                    : '';
                                final revelation =
                                    item.data['revelation']?.toString() ?? '';

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 4),
                                  leading: SizedBox(
                                    width: 34,
                                    child: Center(
                                      child: Text(
                                        num.toString(),
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    displayName,
                                    style: TextStyle(
                                      color: colorScheme.onSurface,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    revelation.isNotEmpty
                                        ? revelation
                                        : 'Surah ke-$num',
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  trailing: arabicName.isNotEmpty
                                      ? Text(
                                          arabicName,
                                          style: _settings.getArabicStyle(
                                            fontSize: 20,
                                            color: colorScheme.primary,
                                          ),
                                        )
                                      : null,
                                  onTap: () {
                                    if (_settings.hapticEnabled) {
                                      AppHaptics.light();
                                    }
                                    Navigator.push(
                                      context,
                                      buildParallaxSlideRoute(DetailSurahPage(
                                        surahNumber: num,
                                        surahName: displayName,
                                        revelation: revelation,
                                      )),
                                    );
                                  },
                                );
                              },
                              separatorBuilder: (context, index) => Divider(
                                color: colorScheme.outlineVariant
                                    .withValues(alpha: 0.35),
                                height: 1,
                                indent: 64,
                                endIndent: 20,
                              ),
                            )
                      : _filteredSurah.isEmpty
                          ? Center(
                              child: Text(
                                'Surah tidak ditemukan',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _filteredSurah.length,
                              itemBuilder: (context, index) {
                                final surah = _filteredSurah[index];
                                final num = (surah['number'] as int?) ?? 1;
                                final displayName = getIndonesianSurahName(
                                  num,
                                  surah['name']?.toString() ?? '',
                                );
                                final arabicName = num >= 1 && num <= 114
                                    ? _arabicNames[num - 1]
                                    : '';

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 4),
                                  leading: SizedBox(
                                    width: 34,
                                    child: Center(
                                      child: Text(
                                        num.toString(),
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    displayName,
                                    style: TextStyle(
                                      color: colorScheme.onSurface,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${surah["revelation"]} • ${surah["numberOfAyahs"]} Ayat',
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  trailing: arabicName.isNotEmpty
                                      ? Text(
                                          arabicName,
                                          style: _settings.getArabicStyle(
                                            fontSize: 20,
                                            color: colorScheme.primary,
                                          ),
                                        )
                                      : null,
                                  onTap: () {
                                    if (_settings.hapticEnabled) {
                                      AppHaptics.light();
                                    }
                                    Navigator.push(
                                      context,
                                      buildParallaxSlideRoute(DetailSurahPage(
                                        surahNumber: num,
                                        surahName: displayName,
                                        revelation: surah['revelation'] ?? '',
                                      )),
                                    );
                                  },
                                );
                              },
                              separatorBuilder: (context, index) => Divider(
                                color: colorScheme.outlineVariant
                                    .withValues(alpha: 0.35),
                                height: 1,
                                indent: 64,
                                endIndent: 20,
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

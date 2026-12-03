import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'main.dart';
import 'app_settings.dart';
import 'utils/quran_text_helper.dart';
import 'utils/search_helper.dart';

// Import halaman kategori
import 'daftar_surah_page.dart';
import 'asmaul_husna_page.dart';
import 'pr13_page.dart';
import 'sholat_sunnah_page.dart';
import 'kumpulan_doa_page.dart';

// Import halaman detail
import 'detail_surah_page.dart';
import 'detail_sholat_page.dart';
import 'detail_doa_page.dart';
import 'pr13_detail_page.dart';

class SearchPage extends StatefulWidget {
  final List<Map<String, dynamic>> searchData;

  const SearchPage({super.key, required this.searchData});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final AppSettings _settings = AppSettings();

  List<String> _searchHistory = [];
  String _query = '';
  String _selectedCategory = 'Semua';

  // ─── Kategori ────────────────────────────────────────────────────────────
  static const _categories = [
    'Semua',
    'Surat',
    'Doa',
    'Sholat',
    'PR 13',
    'Asmaul Husna',
  ];

  // ─── Pencarian Populer ───────────────────────────────────────────────────
  static const _popularSearches = [
    'Doa Perlindungan Asad',
    'Al-Hasyr',
    'Ya-Sin',
    'Al-Fatihah',
    'Ar-Rahman',
    'Dhuha',
    'Sholat Hajat',
    'PR 9',
    'Doa Mohon diselamatkan dari neraka',
  ];

  // ─── SharedPreferences key ───────────────────────────────────────────────
  static const _historyKey = 'search_history';

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _loadHistory();
    // Auto focus the search field
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  // ─── History Persistence ─────────────────────────────────────────────────

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_historyKey) ?? [];
    if (mounted) setState(() => _searchHistory = list);
  }

  Future<void> _addToHistory(String query) async {
    if (query.trim().isEmpty) return;
    _searchHistory.remove(query);
    _searchHistory.insert(0, query);
    if (_searchHistory.length > 10) {
      _searchHistory = _searchHistory.sublist(0, 10);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, _searchHistory);
  }

  Future<void> _removeFromHistory(String query) async {
    setState(() => _searchHistory.remove(query));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, _searchHistory);
  }

  Future<void> _clearHistory() async {
    setState(() => _searchHistory.clear());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  // ─── Search Logic ────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _filteredResults {
    if (_query.trim().isEmpty) return [];
    return widget.searchData.where((item) {
      if (item['type'] == 'Surah' && item['data'] is Map<String, dynamic>) {
        final data = item['data'] as Map<String, dynamic>;
        final surahNum = int.tryParse(data['number']?.toString() ?? '') ?? 0;
        final rawName =
            (data['name_latin'] ?? data['name'] ?? item['title'] ?? '')
                .toString();
        return matchesSurahQuery(surahNum, rawName, _query);
      }
      return SearchHelper.matchesGeneral(
        _query,
        title: (item['title'] ?? '').toString(),
        searchKey: (item['searchKey'] ?? '').toString(),
        category: (item['type'] ?? '').toString(),
        data: item['data'] as Map<String, dynamic>?,
      );
    }).toList();
  }

  // ─── Navigation ──────────────────────────────────────────────────────────

  void _navigate(Map<String, dynamic> item) {
    if (_settings.hapticEnabled) AppHaptics.light();
    _addToHistory(item['title'] ?? _query);

    if (item['type'] == 'Menu') {
      Navigator.push(context, buildParallaxSlideRoute(item['page']));
    } else if (item['type'] == 'Surah') {
      final surahNum = int.parse(item['data']['number'].toString());
      final rawName =
          (item['data']['name_latin'] ?? item['data']['name'] ?? '').toString();
      Navigator.push(
        context,
        buildParallaxSlideRoute(
          DetailSurahPage(
            surahNumber: surahNum,
            surahName: getIndonesianSurahName(surahNum, rawName),
            revelation: item['data']['revelation'] ?? '',
          ),
        ),
      );
    } else if (item['type'] == 'Sholat') {
      Navigator.push(
        context,
        buildParallaxSlideRoute(DetailSholatPage(sholatData: item['data'])),
      );
    } else if (item['type'] == 'PR 13') {
      Navigator.push(
        context,
        buildParallaxSlideRoute(Pr13DetailPage(doaData: item['data'])),
      );
    } else if (item['type'] == 'Doa') {
      Navigator.push(
        context,
        buildParallaxSlideRoute(DetailDoaPage(doaData: item['data'])),
      );
    }
  }

  void _navigateToCategory(String label) {
    if (_settings.hapticEnabled) AppHaptics.light();
    Widget page;
    switch (label) {
      case 'Surat':
        page = const DaftarSurahPage();
        break;
      case 'Doa':
        page = const KumpulanDoaPage();
        break;
      case 'Sholat':
        page = const SholatSunnahPage();
        break;
      case 'PR 13':
        page = const Pr13Page();
        break;
      case 'Asmaul Husna':
        page = const AsmaulHusnaPage();
        break;
      default:
        return;
    }
    Navigator.push(context, buildParallaxSlideRoute(page));
  }

  void _searchFromChip(String text) {
    if (_settings.hapticEnabled) AppHaptics.light();
    setState(() {
      _query = text;
      _controller.text = text;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: text.length),
      );
    });
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isSearching = _query.isNotEmpty;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header & Search Bar (Back Button + Pill Search Field) ────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colorScheme.onSurface,
                      size: 24,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () => Navigator.pop(context),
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
                              controller: _controller,
                              focusNode: _focusNode,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Cari surah, doa, sholat...',
                                hintStyle: TextStyle(
                                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onChanged: (val) => setState(() => _query = val),
                              textInputAction: TextInputAction.search,
                              onSubmitted: (val) {
                                if (val.trim().isNotEmpty) {
                                  _addToHistory(val.trim());
                                }
                              },
                            ),
                          ),
                          if (_query.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _controller.clear();
                                setState(() => _query = '');
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: colorScheme.onSurfaceVariant,
                                  size: 20,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Content ───────────────────────────────────────────────────
            Expanded(
              child: isSearching ? _buildSearchResults() : _buildIdleContent(),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Idle Content (Kategori + Populer + Pilihan + Riwayat) ───────────────

  Widget _buildIdleContent() {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Kategori Pencarian ──────────────────────────────────────
          _buildSectionHeader('Kategori Pencarian')
              .animate()
              .fadeIn(duration: 250.ms),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _categories.asMap().entries.map((entry) {
                final i = entry.key;
                final label = entry.value;
                final isLast = i == _categories.length - 1;
                final isActive = _selectedCategory == label;

                return Padding(
                  padding: EdgeInsets.only(right: isLast ? 0 : 8),
                  child: InkWell(
                    onTap: () {
                      if (_settings.hapticEnabled) AppHaptics.light();
                      setState(() => _selectedCategory = label);
                      if (label != 'Semua') {
                        _navigateToCategory(label);
                      }
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: isActive ? colorScheme.primary : colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: TextStyle(
                          color: isActive ? colorScheme.onPrimary : colorScheme.onSurface,
                          fontSize: 13,
                          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ).animate().fadeIn(delay: 50.ms, duration: 300.ms),
          const SizedBox(height: 24),

          // ── 2. Pencarian Populer ──────────────────────────────────────
          _buildSectionHeader('Pencarian Populer')
              .animate()
              .fadeIn(delay: 100.ms, duration: 250.ms),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: _popularSearches.asMap().entries.map((entry) {
              final i = entry.key;
              final text = entry.value;
              return _buildPopularChip(text, i);
            }).toList(),
          ).animate().fadeIn(delay: 150.ms, duration: 300.ms),

          // ── 3. Riwayat Pencarian (Dinamis) ───────────────────────────
          if (_searchHistory.isNotEmpty) ...[
            const SizedBox(height: 24),
            _buildSectionHeader(
              'Terakhir Dicari',
              trailing: GestureDetector(
                onTap: () {
                  if (_settings.hapticEnabled) AppHaptics.light();
                  _clearHistory();
                },
                child: Text(
                  'Hapus semua',
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ).animate().fadeIn(delay: 200.ms, duration: 250.ms),
            const SizedBox(height: 8),
            _buildHistoryList(colorScheme)
                .animate()
                .fadeIn(delay: 250.ms, duration: 300.ms),
          ],

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Search Results ──────────────────────────────────────────────────────

  Widget _buildSearchResults() {
    final results = _filteredResults;
    final colorScheme = Theme.of(context).colorScheme;

    if (results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 16),
            Text(
              'Tidak ditemukan untuk "$_query"',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 300.ms);
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: results.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        thickness: 1,
        color: colorScheme.outlineVariant.withValues(alpha: 0.25),
      ),
      itemBuilder: (ctx, i) {
        final item = results[i];
        return _buildResultTile(item, i);
      },
    );
  }

  // ─── UI Components ───────────────────────────────────────────────────────

  Widget _buildSectionHeader(String title, {Widget? trailing}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildHistoryList(ColorScheme colorScheme) {
    final recentItems = _searchHistory.take(5).toList();

    return Column(
      children: [
        for (int i = 0; i < recentItems.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.2),
            ),
          InkWell(
            onTap: () => _searchFromChip(recentItems[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      recentItems[i],
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (_settings.hapticEnabled) AppHaptics.light();
                      _removeFromHistory(recentItems[i]);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPopularChip(String text, int index) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _searchFromChip(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildResultTile(Map<String, dynamic> item, int index) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () => _navigate(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['title'] ?? '',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item['type'] ?? '',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 13,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: index * 30))
        .fadeIn(duration: 250.ms);
  }
}

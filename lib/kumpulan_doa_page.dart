import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'detail_doa_page.dart';
import 'app_settings.dart';
import 'main.dart';
import 'utils/search_helper.dart';
import 'theme/app_typography.dart';

class KumpulanDoaPage extends StatefulWidget {
  const KumpulanDoaPage({super.key});

  @override
  State<KumpulanDoaPage> createState() => _KumpulanDoaPageState();
}

class _KumpulanDoaPageState extends State<KumpulanDoaPage> {
  List<String> _categories = ['Semua'];
  List<Map<String, dynamic>> _listDoa = [];
  List<Map<String, dynamic>> _filteredDoa = [];
  bool _isLoading = true;
  String _selectedCategory = 'Semua';
  String _visibleScrollCategory = 'Semua';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _listScrollController = ScrollController();
  final ScrollController _pillScrollController = ScrollController();
  final GlobalKey _listAreaKey = GlobalKey();
  final Map<String, GlobalKey> _sectionKeys = {};
  final Map<String, GlobalKey> _pillKeys = {};
  final AppSettings _settings = AppSettings();

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/kumpulan doa/kumpulan_doa.json');
      final data = json.decode(response);
      final List<Map<String, dynamic>> parsedDoa = [];
      final Set<String> uniqueCategories = {};

      if (data is List) {
        for (final item in data) {
          if (item is Map) {
            final mapItem = Map<String, dynamic>.from(item);
            parsedDoa.add(mapItem);
            final cat = (mapItem['category'] ?? '').toString().trim();
            if (cat.isNotEmpty) {
              uniqueCategories.add(cat);
            }
          }
        }
      }

      final dynamicCategories = ['Semua', ...uniqueCategories];

      if (mounted) {
        setState(() {
          _listDoa = parsedDoa;
          _categories = dynamicCategories;
          if (!_categories.contains(_selectedCategory)) {
            _selectedCategory = 'Semua';
          }
          _isLoading = false;
        });
        _applyFilters();
      }
    } catch (e) {
      debugPrint("Error loading doa: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    final query = _searchController.text.trim();
    setState(() {
      _filteredDoa = _listDoa.where((d) {
        if (_selectedCategory != 'Semua') {
          final cat = (d['category'] ?? '').toString().trim();
          if (cat != _selectedCategory) return false;
        }
        if (query.isEmpty) return true;
        return SearchHelper.matchesGeneral(
          query,
          title: (d['title'] ?? '').toString(),
          searchKey: (d['id'] ?? '').toString(),
        );
      }).toList();
    });
  }

  String _extractShortSource(dynamic item) {
    final raw = (item['notes'] ?? '').toString().trim();
    final fallback = (item['category'] ?? '').toString().trim();
    if (raw.isEmpty) return fallback.isNotEmpty ? fallback : 'Himpunan Doa';

    String firstLine = raw.split('\n').first.trim();
    firstLine = firstLine.replaceFirst(
      RegExp(r'^Versi\s+\d+\s*:?\s*', caseSensitive: false),
      '',
    );
    firstLine = firstLine.replaceFirst(
      RegExp(r'^(Sumber|Riwayat|Catatan)\s*:\s*', caseSensitive: false),
      '',
    );
    firstLine = firstLine.trim();
    return firstLine.isNotEmpty
        ? firstLine
        : (fallback.isNotEmpty ? fallback : 'Himpunan Doa');
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    readJson();
    _searchController.addListener(_applyFilters);
    _listScrollController.addListener(_onListScroll);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _searchController.dispose();
    _listScrollController.removeListener(_onListScroll);
    _listScrollController.dispose();
    _pillScrollController.dispose();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  void _onListScroll() {
    if (_selectedCategory != 'Semua' || !_listScrollController.hasClients) {
      return;
    }

    if (_listScrollController.offset <= 12.0) {
      if (_visibleScrollCategory != 'Semua') {
        setState(() => _visibleScrollCategory = 'Semua');
        _scrollPillIntoView('Semua');
      }
      return;
    }

    final listBox =
        _listAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (listBox == null || !listBox.attached) return;
    final double listTopY = listBox.localToGlobal(Offset.zero).dy;

    String? activeSection;
    for (final cat in _categories) {
      if (cat == 'Semua') continue;
      final key = _sectionKeys[cat];
      final ctx = key?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final relativeY = box.localToGlobal(Offset.zero).dy - listTopY;
      if (relativeY <= 28.0) {
        activeSection = cat;
      }
    }

    if (activeSection != null && activeSection != _visibleScrollCategory) {
      setState(() => _visibleScrollCategory = activeSection!);
      _scrollPillIntoView(activeSection);
    }
  }

  void _scrollPillIntoView(String category) {
    final pillCtx = _pillKeys[category]?.currentContext;
    if (pillCtx == null) return;
    Scrollable.ensureVisible(
      pillCtx,
      alignment: 0.35,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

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
                              style: AppTypography.body(
                                size: 14,
                                weight: FontWeight.w400,
                                color: colorScheme.onSurface,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Cari doa atau niat...',
                                hintStyle: AppTypography.body(
                                  size: 14,
                                  weight: FontWeight.w400,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.7),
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
                                _applyFilters();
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

            // ── Filter Kategori Horizontal (Pill Penuh Tanpa Ikon) ───────────
            SizedBox(
              height: 46,
              child: SingleChildScrollView(
                controller: _pillScrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: _categories.map((category) {
                    final pillKey =
                        _pillKeys.putIfAbsent(category, () => GlobalKey());
                    final bool isSelected = _selectedCategory == 'Semua'
                        ? _visibleScrollCategory == category
                        : _selectedCategory == category;
                    return Padding(
                      key: pillKey,
                      padding: const EdgeInsets.only(right: 8),
                      child: Material(
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            if (_selectedCategory == category &&
                                _visibleScrollCategory == category) {
                              return;
                            }
                            if (_settings.hapticEnabled) {
                              AppHaptics.light();
                            }
                            setState(() {
                              _selectedCategory = category;
                              _visibleScrollCategory = category;
                            });
                            _applyFilters();
                            if (_listScrollController.hasClients) {
                              _listScrollController.jumpTo(0);
                            }
                            _scrollPillIntoView(category);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            child: Text(
                              category,
                              style: AppTypography.label(
                                size: 13,
                                weight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // ── Daftar Doa (Borderless Editorial List) ───────────────────────
            Expanded(
              key: _listAreaKey,
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: colorScheme.primary,
                      ),
                    )
                  : _filteredDoa.isEmpty
                      ? Center(
                          child: Text(
                            'Doa tidak ditemukan',
                            style: AppTypography.body(
                              size: 14,
                              weight: FontWeight.w400,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : _buildDoaList(colorScheme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoaList(ColorScheme colorScheme) {
    final bool showCategorySections = _selectedCategory == 'Semua';

    if (!showCategorySections) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 28),
        itemCount: _filteredDoa.length,
        separatorBuilder: (context, index) => Divider(
          height: 1,
          thickness: 0.6,
          indent: 64,
          endIndent: 20,
          color: colorScheme.outlineVariant.withValues(alpha: 0.25),
        ),
        itemBuilder: (context, index) => _buildDoaRow(
          item: _filteredDoa[index],
          doaList: _filteredDoa,
          doaIndex: index,
          colorScheme: colorScheme,
        ),
      );
    }

    // Kelompokkan doa sesuai urutan kategori JSON ketika filter "Semua" aktif
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final cat in _categories) {
      if (cat != 'Semua') grouped[cat] = [];
    }
    for (final item in _filteredDoa) {
      final rawCat = (item['category'] ?? '').toString().trim();
      final catKey = rawCat.isNotEmpty ? rawCat : 'Lainnya';
      grouped.putIfAbsent(catKey, () => []).add(item);
    }

    final List<Map<String, dynamic>> orderedDoa = [];
    final List<({String? header, bool isFirstHeader, Map<String, dynamic>? item, int doaIndex, bool showDivider})>
        entries = [];

    bool firstHeader = true;
    for (final entry in grouped.entries) {
      if (entry.value.isEmpty) continue;
      entries.add((
        header: entry.key,
        isFirstHeader: firstHeader,
        item: null,
        doaIndex: -1,
        showDivider: false,
      ));
      firstHeader = false;

      for (int i = 0; i < entry.value.length; i++) {
        final doa = entry.value[i];
        final idx = orderedDoa.length;
        orderedDoa.add(doa);
        entries.add((
          header: null,
          isFirstHeader: false,
          item: doa,
          doaIndex: idx,
          showDivider: i < entry.value.length - 1,
        ));
      }
    }

    return ListView.builder(
      controller: _listScrollController,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 28),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final e = entries[index];
        if (e.header != null) {
          final sectionKey =
              _sectionKeys.putIfAbsent(e.header!, () => GlobalKey());
          return Padding(
            key: sectionKey,
            padding: EdgeInsets.fromLTRB(
              20,
              e.isFirstHeader ? 12 : 26,
              20,
              6,
            ),
            child: Text(
              e.header!,
              style: AppTypography.title(
                size: 14.5,
                weight: FontWeight.w600,
                letterSpacing: -0.1,
                color: colorScheme.primary,
              ),
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDoaRow(
              item: e.item!,
              doaList: orderedDoa,
              doaIndex: e.doaIndex,
              colorScheme: colorScheme,
            ),
            if (e.showDivider)
              Divider(
                height: 1,
                thickness: 0.6,
                indent: 64,
                endIndent: 20,
                color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
          ],
        );
      },
    );
  }

  Widget _buildDoaRow({
    required Map<String, dynamic> item,
    required List<Map<String, dynamic>> doaList,
    required int doaIndex,
    required ColorScheme colorScheme,
  }) {
    final title = (item['title'] ?? 'Doa').toString();
    final doaNum = (item['id'] ?? (doaIndex + 1)).toString();
    final shortSource = _extractShortSource(item);

    return InkWell(
      onTap: () {
        if (_settings.hapticEnabled) {
          AppHaptics.light();
        }
        Navigator.push(
          context,
          buildParallaxSlideRoute(DetailDoaPage(
            doaData: item,
            doaList: doaList,
            currentIndex: doaIndex,
          )),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 32,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  doaNum,
                  style: AppTypography.title(
                    size: 13,
                    weight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title(
                      size: 15,
                      weight: FontWeight.w700,
                      letterSpacing: -0.2,
                      height: 1.32,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    shortSource,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      size: 12,
                      weight: FontWeight.w400,
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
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
}

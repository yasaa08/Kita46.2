import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'detail_doa_page.dart';
import 'app_settings.dart';
import 'main.dart';
import 'utils/search_helper.dart';

class KumpulanDoaPage extends StatefulWidget {
  const KumpulanDoaPage({super.key});

  @override
  State<KumpulanDoaPage> createState() => _KumpulanDoaPageState();
}

class _KumpulanDoaPageState extends State<KumpulanDoaPage> {
  List _listDoa = [];
  List _filteredDoa = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/kumpulan doa/kumpulan_doa.json');
      final data = json.decode(response);
      if (mounted) {
        setState(() {
          _listDoa = data;
          _filteredDoa = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading doa: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filter(String query) {
    setState(() {
      if (query.trim().isEmpty) {
        _filteredDoa = _listDoa;
      } else {
        _filteredDoa = _listDoa
            .where((d) => SearchHelper.matchesGeneral(
                  query,
                  title: (d['title'] ?? '').toString(),
                  searchKey: (d['id'] ?? '').toString(),
                ))
            .toList();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    readJson();
    _searchController.addListener(() => _filter(_searchController.text));
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _searchController.dispose();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final bg = bgColor;
    final surface = surfaceColor;
    final text = textColor;

    final isDark = settings.isDarkMode;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text('Kumpulan Doa',
            style: TextStyle(fontWeight: FontWeight.w600, color: text)),
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Premium Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: textColor, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Cari doa harian...',
                  hintStyle: TextStyle(
                    color: textColor.withOpacity(0.4),
                    fontSize: 14,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 10),
                    child: Icon(Icons.search_rounded, color: sageColor, size: 20),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 44),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded,
                              color: textColor.withOpacity(0.5),
                              size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _filter('');
                          })
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.1),

          // Daftar Doa
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: sageColor))
                : _filteredDoa.isEmpty
                    ? Center(
                        child: Text('Doa tidak ditemukan',
                            style: TextStyle(
                              color: textColor.withOpacity(0.4),
                            )))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        itemCount: _filteredDoa.length,
                        itemBuilder: (context, index) {
                          final item = _filteredDoa[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () {
                                  if (settings.hapticEnabled) {
                                    HapticFeedback.lightImpact();
                                  }
                                  Navigator.push(
                                    context,
                                    buildSlideRoute(DetailDoaPage(
                                      doaData: item,
                                      doaList:
                                          _filteredDoa.cast<Map<String, dynamic>>(),
                                      currentIndex: index,
                                    )),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 16, horizontal: 20),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: sageColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Icon(Icons.self_improvement_rounded,
                                            color: sageColor, size: 20),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Text(
                                          item['title'] ?? 'Doa',
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w500,
                                              color: textColor),
                                        ),
                                      ),
                                      Icon(Icons.arrow_forward_ios_rounded,
                                          size: 14,
                                          color: textColor.withOpacity(0.2)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

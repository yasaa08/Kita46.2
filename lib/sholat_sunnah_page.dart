import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'detail_sholat_page.dart';
import 'app_settings.dart';
import 'main.dart';
import 'theme/app_typography.dart';

class SholatSunnahPage extends StatefulWidget {
  const SholatSunnahPage({super.key});

  @override
  State<SholatSunnahPage> createState() => _SholatSunnahPageState();
}

class _SholatSunnahPageState extends State<SholatSunnahPage> {
  List<Map<String, dynamic>> _listSholat = [];
  bool _isLoading = true;
  final AppSettings _settings = AppSettings();

  /// Meratakan elemen JSON (termasuk jika ada nested List) dan hanya
  /// mengambil item bertipe Map secara aman agar tidak crash saat membaca field.
  List<Map<String, dynamic>> _parseSholatItems(dynamic raw) {
    final result = <Map<String, dynamic>>[];
    void collect(dynamic node) {
      if (node is Map) {
        result.add(Map<String, dynamic>.from(node));
      } else if (node is List) {
        for (final element in node) {
          collect(element);
        }
      }
    }

    collect(raw);
    return result;
  }

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/Sholat sunnah/Sholatsunnah.json');
      final data = json.decode(response);
      final parsed = _parseSholatItems(data);
      if (mounted) {
        setState(() {
          _listSholat = parsed;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading sholat: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    readJson();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Sholat Sunnah',
          style: AppTypography.title(
            size: 18,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: colorScheme.primary,
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 28),
              itemCount: _listSholat.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 64,
                endIndent: 20,
                color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
              itemBuilder: (context, index) {
                final dynamic rawItem = _listSholat[index];
                if (rawItem is! Map) return const SizedBox.shrink();
                final item = Map<String, dynamic>.from(rawItem);
                final title = (item['title'] ?? 'Sholat').toString();
                final sholatNum = (item['id'] ?? (index + 1)).toString();

                return InkWell(
                  onTap: () {
                    if (_settings.hapticEnabled) {
                      AppHaptics.light();
                    }
                    Navigator.push(
                      context,
                      buildParallaxSlideRoute(DetailSholatPage(
                        sholatData: item,
                        sholatList: _listSholat,
                        currentIndex: index,
                      )),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            sholatNum,
                            style: AppTypography.title(
                              size: 14,
                              weight: FontWeight.w600,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: AppTypography.title(
                              size: 16,
                              weight: FontWeight.w600,
                              letterSpacing: -0.2,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

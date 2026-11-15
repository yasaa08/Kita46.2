import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'detail_sholat_page.dart';
import 'app_settings.dart';
import 'main.dart';

class SholatSunnahPage extends StatefulWidget {
  const SholatSunnahPage({super.key});

  @override
  State<SholatSunnahPage> createState() => _SholatSunnahPageState();
}

class _SholatSunnahPageState extends State<SholatSunnahPage> {
  List _listSholat = [];
  bool _isLoading = true;
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/Sholat sunnah/Sholatsunnah.json');
      final data = json.decode(response);
      if (mounted) {
        setState(() {
          _listSholat = data;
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
    final settings = _settings;
    final bg = bgColor;
    final surface = surfaceColor;
    final text = textColor;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text('Sholat Sunnah',
            style: TextStyle(fontWeight: FontWeight.w600, color: text)),
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: sageColor))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              itemCount: _listSholat.length,
              itemBuilder: (context, index) {
                final item = _listSholat[index];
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
                          buildSlideRoute(DetailSholatPage(
                            sholatData: item,
                            sholatList:
                                _listSholat.cast<Map<String, dynamic>>(),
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
                              child: Icon(Icons.mosque_rounded,
                                  color: sageColor, size: 20),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                item['title'] ?? 'Sholat',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: text),
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios_rounded,
                                size: 14, color: text.withOpacity(0.2)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

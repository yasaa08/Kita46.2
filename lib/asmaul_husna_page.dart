// lib/asmaul_husna_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';

import 'app_settings.dart';
import 'theme/app_typography.dart';

class AsmaulHusnaPage extends StatefulWidget {
  const AsmaulHusnaPage({super.key});

  @override
  State<AsmaulHusnaPage> createState() => _AsmaulHusnaPageState();
}

class _AsmaulHusnaPageState extends State<AsmaulHusnaPage> {
  List _asmaulHusna = [];
  bool _isLoading = true;
  final AppSettings _settings = AppSettings();

  Future<void> readJson() async {
    try {
      final String response =
          await rootBundle.loadString('assets/Asmaul husna/asmaul_husna.json');
      final data = json.decode(response);
      if (mounted) {
        setState(() {
          _asmaulHusna = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error reading Asmaul Husna JSON: $e");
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
          'Asmaul Husna',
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
              child: CircularProgressIndicator(color: colorScheme.primary),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10.0,
                mainAxisSpacing: 10.0,
                childAspectRatio: 0.95,
              ),
              itemCount: _asmaulHusna.length,
              itemBuilder: (context, index) {
                final item = Map<String, dynamic>.from(_asmaulHusna[index]);
                final order = index + 1;
                final total = _asmaulHusna.length;

                if (index >= 12) {
                  return AsmaulHusnaCard(
                    itemData: item,
                    order: order,
                    totalCount: total,
                  );
                }
                return TweenAnimationBuilder<double>(
                  duration: Duration(milliseconds: 200 + (index % 12 * 60)),
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.scale(
                      scale: 0.85 + (0.15 * value),
                      child: child,
                    ),
                  ),
                  child: AsmaulHusnaCard(
                    itemData: item,
                    order: order,
                    totalCount: total,
                  ),
                );
              },
            ),
    );
  }
}

// ─── Kartu Asmaul Husna ───────────────────────────────────────────────────────
class AsmaulHusnaCard extends StatefulWidget {
  final Map<String, dynamic> itemData;
  final int order;
  final int totalCount;

  const AsmaulHusnaCard({
    super.key,
    required this.itemData,
    required this.order,
    required this.totalCount,
  });

  @override
  State<AsmaulHusnaCard> createState() => _AsmaulHusnaCardState();
}

class _AsmaulHusnaCardState extends State<AsmaulHusnaCard> {
  bool _pressed = false;

  void _showDetail(BuildContext context) {
    final settings = AppSettings();
    final colorScheme = Theme.of(context).colorScheme;

    if (settings.hapticEnabled) AppHaptics.light();

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surfaceContainerLow,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'ASMAUL HUSNA • ${widget.order} / ${widget.totalCount}',
                    style: AppTypography.label(
                      size: 11,
                      weight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    (widget.itemData['arabic'] ?? '').toString(),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: settings.getArabicStyle(
                      fontSize: 40,
                      color: cs.onSurface,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    (widget.itemData['latin'] ?? '').toString(),
                    textAlign: TextAlign.center,
                    style: AppTypography.headline(
                      size: 20,
                      weight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 48,
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: cs.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    (widget.itemData['translation'] ?? '').toString(),
                    textAlign: TextAlign.center,
                    style: AppTypography.body(
                      size: 16,
                      weight: FontWeight.w400,
                      color: cs.onSurface.withValues(alpha: 0.8),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        _showDetail(context);
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 7,
                left: 9,
                child: Text(
                  '${widget.order}',
                  style: AppTypography.label(
                    size: 10,
                    weight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Center(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          (widget.itemData['arabic'] ?? '').toString(),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'LPMQ',
                            fontSize: 27,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (widget.itemData['latin'] ?? '').toString(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          size: 11.5,
                          weight: FontWeight.w500,
                          height: 1.2,
                          color: colorScheme.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_settings.dart';
import 'widgets/top_notification.dart';

class ThemeColorPage extends StatefulWidget {
  const ThemeColorPage({super.key});

  @override
  State<ThemeColorPage> createState() => _ThemeColorPageState();
}

class _ThemeColorPageState extends State<ThemeColorPage> {
  final AppSettings _settings = AppSettings.instance;

  // Working state (allows instant preview before saving)
  late String _selectedKey;
  late int _customColorValue;
  late ThemeMode _previewThemeMode;

  @override
  void initState() {
    super.initState();
    _selectedKey = _settings.themeColorKey;
    _customColorValue = _settings.customColorValue;
    _previewThemeMode = _settings.themeMode;
  }

  bool get _isEffectiveDark {
    if (_previewThemeMode == ThemeMode.system) {
      final brightness = MediaQuery.maybeOf(context)?.platformBrightness ??
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
      return brightness == Brightness.dark;
    }
    return _previewThemeMode == ThemeMode.dark;
  }

  Color get _currentAccentColor {
    if (_selectedKey == 'system') {
      if (_settings.systemAccentColor != null) {
        return _isEffectiveDark
            ? _adjustColorForDark(_settings.systemAccentColor!)
            : _adjustColorForLight(_settings.systemAccentColor!);
      }
      return _isEffectiveDark
          ? const Color(0xFF88C9A1)
          : const Color(0xFF1B6B46);
    }
    if (_selectedKey == 'custom') {
      final base = Color(_customColorValue);
      return _isEffectiveDark
          ? _adjustColorForDark(base)
          : _adjustColorForLight(base);
    }
    final palette = AppSettings.getPaletteByKey(_selectedKey);
    return _isEffectiveDark
        ? palette.primary
        : _adjustColorForLight(palette.primary);
  }

  Color get _currentBgColor {
    if (_selectedKey == 'system' && _settings.systemAccentColor != null) {
      return _isEffectiveDark
          ? _calculateDarkBg(_settings.systemAccentColor!)
          : _calculateLightBg(_settings.systemAccentColor!);
    }
    if (_selectedKey == 'custom') {
      final col = Color(_customColorValue);
      return _isEffectiveDark ? _calculateDarkBg(col) : _calculateLightBg(col);
    }
    final palette = AppSettings.getPaletteByKey(_selectedKey);
    return _isEffectiveDark ? palette.darkBg : palette.lightBg;
  }

  Color get _currentSurfaceColor {
    if (_selectedKey == 'system' && _settings.systemAccentColor != null) {
      return _isEffectiveDark
          ? _calculateDarkSurface(_settings.systemAccentColor!)
          : Colors.white;
    }
    if (_selectedKey == 'custom') {
      final col = Color(_customColorValue);
      return _isEffectiveDark ? _calculateDarkSurface(col) : Colors.white;
    }
    final palette = AppSettings.getPaletteByKey(_selectedKey);
    return _isEffectiveDark ? palette.darkSurface : palette.lightSurface;
  }

  Color get _currentContainerColor {
    final acc = _currentAccentColor;
    return _isEffectiveDark ? acc.withOpacity(0.18) : acc.withOpacity(0.12);
  }

  Color get _currentContainerBorderColor {
    final acc = _currentAccentColor;
    return _isEffectiveDark ? acc.withOpacity(0.28) : acc.withOpacity(0.20);
  }

  Color _adjustColorForDark(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness(hsl.lightness.clamp(0.65, 0.82))
        .withSaturation(hsl.saturation.clamp(0.5, 0.9))
        .toColor();
  }

  Color _adjustColorForLight(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness(hsl.lightness.clamp(0.30, 0.45))
        .withSaturation(hsl.saturation.clamp(0.6, 0.95))
        .toColor();
  }

  Color _calculateDarkBg(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.20).withLightness(0.08).toColor();
  }

  Color _calculateDarkSurface(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.22).withLightness(0.13).toColor();
  }

  Color _calculateLightBg(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withSaturation(0.15).withLightness(0.97).toColor();
  }

  Future<void> _saveSettings() async {
    if (_settings.hapticEnabled) HapticFeedback.mediumImpact();
    await _settings.setThemeColor(
      key: _selectedKey,
      customColorValue: _customColorValue,
    );
    await _settings.setThemeMode(_previewThemeMode);

    if (mounted) {
      showTopNotification(context, "Tema warna berhasil diterapkan");
      Navigator.of(context).pop();
    }
  }

  void _openCustomColorPicker() {
    if (_settings.hapticEnabled) HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _CustomColorSheet(
        initialColor: Color(_customColorValue),
        onColorSelected: (col) {
          setState(() {
            _customColorValue = col.value;
            _selectedKey = 'custom';
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isEffectiveDark;
    final bg = _currentBgColor;
    final surface = _currentSurfaceColor;
    final accent = _currentAccentColor;
    final container = _currentContainerColor;
    final containerBorder = _currentContainerBorderColor;
    final text = isDark ? Colors.white : const Color(0xFF16191F);
    final subtext = isDark ? Colors.white70 : const Color(0xFF6B7280);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top App Bar ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded,
                        color: text, size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    "Warna & Tema",
                    style: TextStyle(
                      color: text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  // Quick Theme Brightness toggle
                  Container(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: containerBorder,
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildModeIcon(
                          ThemeMode.light,
                          Icons.wb_sunny_rounded,
                          accent,
                          text,
                        ),
                        _buildModeIcon(
                          ThemeMode.dark,
                          Icons.dark_mode_rounded,
                          accent,
                          text,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Scrollable Body ─────────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionHeader("Pilihan Warna Tema", text),
                    const SizedBox(height: 14),

                    // Grid 2 Kolom untuk 3 Warna Bawaan + Kustom Sendiri
                    GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.35,
                      ),
                      children: [
                        // 1. Green Sage
                        _buildTriadPaletteCard(
                          paletteKey: AppSettings.paletteGreenSage.key,
                          title: AppSettings.paletteGreenSage.name,
                          triad: AppSettings.getTriadColors(
                              AppSettings.paletteGreenSage.key),
                          isSelected:
                              _selectedKey == AppSettings.paletteGreenSage.key,
                          surface: surface,
                          text: text,
                          accent: accent,
                          isDark: isDark,
                        ),

                        // 2. Biru Samudra
                        _buildTriadPaletteCard(
                          paletteKey: AppSettings.paletteBiruSamudra.key,
                          title: AppSettings.paletteBiruSamudra.name,
                          triad: AppSettings.getTriadColors(
                              AppSettings.paletteBiruSamudra.key),
                          isSelected:
                              _selectedKey == AppSettings.paletteBiruSamudra.key,
                          surface: surface,
                          text: text,
                          accent: accent,
                          isDark: isDark,
                        ),

                        // 3. Marun Senja
                        _buildTriadPaletteCard(
                          paletteKey: AppSettings.paletteMarunSenja.key,
                          title: AppSettings.paletteMarunSenja.name,
                          triad: AppSettings.getTriadColors(
                              AppSettings.paletteMarunSenja.key),
                          isSelected:
                              _selectedKey == AppSettings.paletteMarunSenja.key,
                          surface: surface,
                          text: text,
                          accent: accent,
                          isDark: isDark,
                        ),

                        // 4. Kustom Sendiri
                        _buildTriadPaletteCard(
                          paletteKey: 'custom',
                          title: "Kustom Sendiri",
                          triad: AppSettings.getTriadColors(
                            'custom',
                            customCol: _customColorValue,
                          ),
                          isSelected: _selectedKey == 'custom',
                          surface: surface,
                          text: text,
                          accent: accent,
                          isDark: isDark,
                          badge: "KUSTOM",
                          onTapOverride: _openCustomColorPicker,
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),

            // ── Save Button ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _saveSettings,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor:
                        isDark ? const Color(0xFF11141A) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Terapkan Tema Warna",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color text) {
    return Text(
      title,
      style: TextStyle(
        color: text,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _buildModeIcon(
    ThemeMode mode,
    IconData icon,
    Color accent,
    Color text,
  ) {
    final isSel = _previewThemeMode == mode;
    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) HapticFeedback.selectionClick();
        setState(() => _previewThemeMode = mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: isSel ? accent.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          icon,
          size: 17,
          color: isSel ? accent : text.withOpacity(0.45),
        ),
      ),
    );
  }

  // ── Palette Card with 3 Overlapping Circles (Matching User Image) ─────────
  Widget _buildTriadPaletteCard({
    required String paletteKey,
    required String title,
    required List<Color> triad,
    required bool isSelected,
    required Color surface,
    required Color text,
    required Color accent,
    required bool isDark,
    String? badge,
    VoidCallback? onTapOverride,
  }) {
    return GestureDetector(
      onTap: onTapOverride ??
          () {
            if (_settings.hapticEnabled) HapticFeedback.selectionClick();
            setState(() => _selectedKey = paletteKey);
          },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? accent : (isDark ? Colors.white12 : Colors.black12),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accent.withOpacity(0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top: Badge or Icon
            Row(
              children: [
                if (badge != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: triad[0].withOpacity(0.18),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        color: triad[0],
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                const Spacer(),
                if (isSelected)
                  Icon(Icons.check_circle_rounded, color: accent, size: 18),
              ],
            ),

            // Middle: 3 Overlapping Circles (Persis Gambar Referensi User)
            Center(
              child: _buildTriadCircles(triad, size: 34, overlap: 11),
            ),

            // Bottom: Title Only
            Center(
              child: Text(
                title.split('(').first.trim(),
                style: TextStyle(
                  color: text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 3 Overlapping Circles Component ───────────────────────────────────────
  Widget _buildTriadCircles(List<Color> colors,
      {double size = 36, double overlap = 12}) {
    return SizedBox(
      height: size,
      width: (size * 3) - (overlap * 2),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            left: 0,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: colors[0],
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colors[0].withOpacity(0.3),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: size - overlap,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: colors[1].withOpacity(0.85),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            left: (size - overlap) * 2,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: colors[2].withOpacity(0.85),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Custom Color Bottom Sheet ───────────────────────────────────────────────
class _CustomColorSheet extends StatefulWidget {
  final Color initialColor;
  final ValueChanged<Color> onColorSelected;

  const _CustomColorSheet({
    required this.initialColor,
    required this.onColorSelected,
  });

  @override
  State<_CustomColorSheet> createState() => _CustomColorSheetState();
}

class _CustomColorSheetState extends State<_CustomColorSheet> {
  late double _hue;
  late double _saturation;
  late double _lightness;

  static const List<Color> _swatches = [
    Color(0xFFE53935), // Red
    Color(0xFFD81B60), // Crimson
    Color(0xFF8E24AA), // Purple
    Color(0xFF5E35B1), // Deep Purple
    Color(0xFF3949AB), // Indigo
    Color(0xFF1E88E5), // Blue
    Color(0xFF039BE5), // Light Blue
    Color(0xFF00ACC1), // Cyan
    Color(0xFF00897B), // Teal
    Color(0xFF43A047), // Green
    Color(0xFF7CB342), // Light Green
    Color(0xFFC0CA33), // Lime
    Color(0xFFFDD835), // Yellow
    Color(0xFFFFB300), // Amber
    Color(0xFFFB8C00), // Orange
    Color(0xFFF4511E), // Deep Orange
  ];

  @override
  void initState() {
    super.initState();
    final hsl = HSLColor.fromColor(widget.initialColor);
    _hue = hsl.hue;
    _saturation = hsl.saturation.clamp(0.4, 1.0);
    _lightness = hsl.lightness.clamp(0.3, 0.7);
  }

  Color get _currentColor {
    return HSLColor.fromAHSL(1.0, _hue, _saturation, _lightness).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF1E2028) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF121318);
    final curCol = _currentColor;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  "Pilih Warna Kustom",
                  style: TextStyle(
                    color: text,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: curCol,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: curCol.withOpacity(0.4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Hue Slider
            Text(
              "Spektrum Warna (Hue)",
              style: TextStyle(
                color: text.withOpacity(0.7),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFF0000),
                    Color(0xFFFFFF00),
                    Color(0xFF00FF00),
                    Color(0xFF00FFFF),
                    Color(0xFF0000FF),
                    Color(0xFFFF00FF),
                    Color(0xFFFF0000),
                  ],
                ),
              ),
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 0,
                  thumbColor: Colors.white,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 12,
                    elevation: 3,
                  ),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  value: _hue,
                  min: 0,
                  max: 360,
                  onChanged: (val) => setState(() => _hue = val),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Quick Swatches
            Text(
              "Warna Populer",
              style: TextStyle(
                color: text.withOpacity(0.7),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _swatches.map((col) {
                final isMatch =
                    col.value == curCol.value ||
                    (col.red == curCol.red &&
                        col.green == curCol.green &&
                        col.blue == curCol.blue);
                return GestureDetector(
                  onTap: () {
                    final hsl = HSLColor.fromColor(col);
                    setState(() {
                      _hue = hsl.hue;
                      _saturation = hsl.saturation;
                      _lightness = hsl.lightness;
                    });
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: col,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isMatch ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: isMatch
                          ? [
                              BoxShadow(
                                color: col.withOpacity(0.6),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            // Confirm Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () {
                  widget.onColorSelected(curCol);
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: curCol,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  "Terapkan Warna Ini",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

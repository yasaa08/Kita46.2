import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'widgets/top_notification.dart';

class ThemeColorPage extends StatefulWidget {
  const ThemeColorPage({super.key});

  @override
  State<ThemeColorPage> createState() => _ThemeColorPageState();
}

class _ThemeColorPageState extends State<ThemeColorPage> {
  final AppSettings _settings = AppSettings.instance;

  late String _selectedKey;
  late ThemeMode _previewThemeMode;

  @override
  void initState() {
    super.initState();
    _selectedKey = AppSettings.getPaletteByKey(_settings.themeColorKey).key;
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
    final palette = AppSettings.getPaletteByKey(_selectedKey);
    if (_isEffectiveDark) return palette.primary;
    final hsl = HSLColor.fromColor(palette.primary);
    return hsl
        .withLightness(0.38)
        .withSaturation(hsl.saturation.clamp(0.06, 0.34))
        .toColor();
  }

  Future<void> _saveSettings() async {
    if (_settings.hapticEnabled) AppHaptics.medium();
    await _settings.setThemeColor(key: _selectedKey);
    await _settings.setThemeMode(_previewThemeMode);

    if (mounted) {
      showTopNotification(context, "Warna tema berhasil diterapkan");
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final isDark = _isEffectiveDark;
    final surface = colorScheme.surfaceContainer;
    final accent = _currentAccentColor;
    final text = colorScheme.onSurface;
    final muted = colorScheme.onSurfaceVariant;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top App Bar ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: text, size: 24),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    "Warna Tema",
                    style: TextStyle(
                      color: text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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

            // ── Palet Muted / Earthy Editorial (6 Pilihan) ──────────────────
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Warna Aksen",
                      style: TextStyle(
                        color: text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Berlaku pada tombol, indikator aktif, dan penanda ayat.",
                      style: TextStyle(
                        color: muted,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: AppSettings.allPalettes.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.38,
                      ),
                      itemBuilder: (context, index) {
                        final palette = AppSettings.allPalettes[index];
                        final isSelected = _selectedKey == palette.key;
                        return _buildTriadPaletteCard(
                          palette: palette,
                          isSelected: isSelected,
                          surface: surface,
                          text: text,
                          muted: muted,
                          checkColor: accent,
                        );
                      },
                    ),
                    const SizedBox(height: 24),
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
                        isDark ? const Color(0xFF1A1C19) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Terapkan Warna Tema",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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

  Widget _buildModeIcon(
    ThemeMode mode,
    IconData icon,
    Color accent,
    Color text,
  ) {
    final isSel = _previewThemeMode == mode;
    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.selection();
        setState(() => _previewThemeMode = mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: isSel ? accent.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          icon,
          size: 17,
          color: isSel ? accent : text.withValues(alpha: 0.45),
        ),
      ),
    );
  }

  Widget _buildTriadPaletteCard({
    required ThemeColorPalette palette,
    required bool isSelected,
    required Color surface,
    required Color text,
    required Color muted,
    required Color checkColor,
  }) {
    final triad = [palette.primary, palette.secondary, palette.tertiary];

    return GestureDetector(
      onTap: () {
        if (_settings.hapticEnabled) AppHaptics.selection();
        setState(() => _selectedKey = palette.key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: isSelected
              ? Border.all(
                  color: checkColor.withValues(alpha: 0.55),
                  width: 1.2,
                )
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              height: 18,
              child: Row(
                children: [
                  const Spacer(),
                  if (isSelected)
                    Icon(
                      Icons.check_circle_rounded,
                      color: checkColor,
                      size: 18,
                    ),
                ],
              ),
            ),
            Center(
              child: _buildTriadCircles(triad, size: 32, overlap: 10),
            ),
            Center(
              child: Text(
                palette.name,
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

  Widget _buildTriadCircles(
    List<Color> colors, {
    double size = 32,
    double overlap = 10,
  }) {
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
              ),
            ),
          ),
          Positioned(
            left: size - overlap,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: colors[1].withValues(alpha: 0.88),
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
                color: colors[2].withValues(alpha: 0.88),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

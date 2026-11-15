import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_settings.dart';
import 'top_notification.dart';

/// Preset tema latar belakang untuk kartu ayat ala Strava
class ShareCardTheme {
  final String id;
  final String name;
  final Color? solidColor;
  final Gradient? gradient;
  final bool isTransparent;
  final Color textColor;
  final Color secondaryTextColor;
  final Color accentColor;
  final Color badgeBgColor;

  const ShareCardTheme({
    required this.id,
    required this.name,
    this.solidColor,
    this.gradient,
    this.isTransparent = false,
    required this.textColor,
    required this.secondaryTextColor,
    required this.accentColor,
    required this.badgeBgColor,
  });
}

class ShareAyahSheet extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final String revelation;
  final String verseNumber;
  final String arabText;
  final String translationText;

  const ShareAyahSheet({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.revelation,
    required this.verseNumber,
    required this.arabText,
    required this.translationText,
  });

  static Future<void> show(
    BuildContext context, {
    required int surahNumber,
    required String surahName,
    required String revelation,
    required String verseNumber,
    required String arabText,
    required String translationText,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareAyahSheet(
        surahNumber: surahNumber,
        surahName: surahName,
        revelation: revelation,
        verseNumber: verseNumber,
        arabText: arabText,
        translationText: translationText,
      ),
    );
  }

  @override
  State<ShareAyahSheet> createState() => _ShareAyahSheetState();
}

class _ShareAyahSheetState extends State<ShareAyahSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isExporting = false;

  // State kustomisasi kartu
  late String _selectedThemeId;
  late String _selectedFontFamily;
  late double _fontSize;
  bool _showTranslation = true;
  bool _isCenterAligned = true;

  // Daftar tema background ala Strava
  final List<ShareCardTheme> _themes = const [
    ShareCardTheme(
      id: 'black',
      name: 'OLED Black',
      solidColor: Color(0xFF0A0B0A),
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFD1D5DB),
      accentColor: Color(0xFF86EFAC),
      badgeBgColor: Color(0x2AFFFFFF),
    ),
    ShareCardTheme(
      id: 'transparent',
      name: 'Transparan (No BG)',
      isTransparent: true,
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFE5E7EB),
      accentColor: Color(0xFF86EFAC),
      badgeBgColor: Color(0x33000000),
    ),
    ShareCardTheme(
      id: 'sage',
      name: 'Kita Sage',
      solidColor: Color(0xFF1E382B),
      textColor: Color(0xFFF4FBF6),
      secondaryTextColor: Color(0xFFD6EADF),
      accentColor: Color(0xFFA7E8BD),
      badgeBgColor: Color(0x22FFFFFF),
    ),
    ShareCardTheme(
      id: 'slate',
      name: 'Dark Slate',
      solidColor: Color(0xFF1E2229),
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFCBD5E1),
      accentColor: Color(0xFF93C5FD),
      badgeBgColor: Color(0x26FFFFFF),
    ),
    ShareCardTheme(
      id: 'white',
      name: 'Pure White',
      solidColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF111827),
      secondaryTextColor: Color(0xFF4B5563),
      accentColor: Color(0xFF1B6B46),
      badgeBgColor: Color(0xFFF3F4F6),
    ),
    ShareCardTheme(
      id: 'cream',
      name: 'Soft Paper',
      solidColor: Color(0xFFF7F4EB),
      textColor: Color(0xFF292524),
      secondaryTextColor: Color(0xFF57534E),
      accentColor: Color(0xFF854D0E),
      badgeBgColor: Color(0xFFE7E5E4),
    ),
    ShareCardTheme(
      id: 'emerald_gradient',
      name: 'Emerald',
      gradient: LinearGradient(
        colors: [Color(0xFF0F3826), Color(0xFF1B6B46), Color(0xFF0D281E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFE2E8F0),
      accentColor: Color(0xFF6EE7B7),
      badgeBgColor: Color(0x26FFFFFF),
    ),
    ShareCardTheme(
      id: 'midnight_gradient',
      name: 'Midnight',
      gradient: LinearGradient(
        colors: [Color(0xFF09111E), Color(0xFF16253D), Color(0xFF0F172A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFCBD5E1),
      accentColor: Color(0xFF93C5FD),
      badgeBgColor: Color(0x26FFFFFF),
    ),
    ShareCardTheme(
      id: 'warm_gradient',
      name: 'Warm Amber',
      gradient: LinearGradient(
        colors: [Color(0xFF231815), Color(0xFF44281D), Color(0xFF1A120E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      textColor: Colors.white,
      secondaryTextColor: Color(0xFFE7E5E4),
      accentColor: Color(0xFFFCD34D),
      badgeBgColor: Color(0x26FFFFFF),
    ),
  ];

  ShareCardTheme get _activeTheme => _themes.firstWhere(
        (t) => t.id == _selectedThemeId,
        orElse: () => _themes.first,
      );

  @override
  void initState() {
    super.initState();
    final settings = AppSettings();
    _selectedThemeId = settings.isDarkMode ? 'black' : 'sage';
    _selectedFontFamily = settings.arabicFontFamily;
    _fontSize = settings.arabicFontSize.clamp(22.0, 34.0);
  }

  String _toArabicDigits(String input) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return input.split('').map((char) {
      final digit = int.tryParse(char);
      return digit != null ? arabicDigits[digit] : char;
    }).join();
  }

  Future<Uint8List?> _captureCardBytes() async {
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      // Render pada pixelRatio 3.0 untuk hasil sangat tajam (crisp resolution)
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[ShareAyah] Capture error: $e');
      return null;
    }
  }

  Future<void> _shareImage() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      final bytes = await _captureCardBytes();
      if (bytes == null) {
        if (mounted) {
          showTopNotification(context, "Gagal membuat gambar ayat",
              bgColor: Colors.redAccent);
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final fileName =
          'kita46_QS_${widget.surahNumber}_${widget.verseNumber}_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(bytes);

      final shareText =
          'QS. ${widget.surahName} [${widget.surahNumber}:${widget.verseNumber}]\n\n'
          '${widget.arabText}\n\n'
          '"${widget.translationText}"\n\n'
          'Dibagikan dari Kita 46.2';

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
        subject: 'QS. ${widget.surahName} Ayat ${widget.verseNumber}',
      );
    } catch (e) {
      debugPrint('[ShareAyah] Share error: $e');
      if (mounted) {
        showTopNotification(context, "Terjadi kesalahan saat membagikan",
            bgColor: Colors.redAccent);
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _copyText() {
    final text =
        'QS. ${widget.surahName} [${widget.surahNumber}:${widget.verseNumber}]\n\n'
        '${widget.arabText}\n\n'
        '"${widget.translationText}"\n\n'
        'Dibagikan dari Kita 46.2';

    Clipboard.setData(ClipboardData(text: text));
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
    showTopNotification(context, "Teks ayat berhasil disalin!");
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final activeTheme = _activeTheme;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      margin: EdgeInsets.only(bottom: bottomPadding),
      decoration: BoxDecoration(
        color: settings.bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Drag Handle & Header ──────────────────────────────────────
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: settings.textColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: settings.sageColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.palette_rounded,
                      color: settings.sageColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Bagikan Ayat",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: settings.textColor,
                        ),
                      ),
                      Text(
                        "${widget.surahName} : Ayat ${widget.verseNumber}",
                        style: TextStyle(
                          fontSize: 12,
                          color: settings.textColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: settings.textColor.withValues(alpha: 0.6)),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Tutup',
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),

          // ── Scrollable Body: Card Preview & Controls ──────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── PREVIEW CARD AREA ─────────────────────────────────
                  _buildPreviewContainer(activeTheme),
                  const SizedBox(height: 20),

                  // ── BACKGROUND PICKER (STRAVA STYLE) ──────────────────
                  _buildSectionTitle(
                      "PILIH BACKGROUND", Icons.format_paint_rounded),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 58,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _themes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, idx) {
                        final theme = _themes[idx];
                        final isSelected = theme.id == _selectedThemeId;
                        return _buildThemeTile(theme, isSelected);
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── CUSTOMIZATION CONTROLS ────────────────────────────
                  _buildSectionTitle(
                      "KUSTOMISASI TAMPILAN", Icons.tune_rounded),
                  const SizedBox(height: 10),

                  // Toggle Terjemahan & Rata Tengah
                  Container(
                    decoration: BoxDecoration(
                      color: settings.surfaceColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: settings.textColor.withValues(alpha: 0.06),
                      ),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Column(
                      children: [
                        _buildSwitchRow(
                          title: "Tampilkan Terjemahan",
                          value: _showTranslation,
                          onChanged: (val) =>
                              setState(() => _showTranslation = val),
                        ),
                        const Divider(height: 1),
                        _buildSwitchRow(
                          title: "Rata Tengah Teks",
                          value: _isCenterAligned,
                          onChanged: (val) =>
                              setState(() => _isCenterAligned = val),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Font Family Selector
                  Text(
                    "Jenis Huruf Arab",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: settings.textColor.withValues(alpha: 0.6),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: AppSettings.arabicFontOptions.map((f) {
                        final isSelected = _selectedFontFamily == f.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.name),
                            selected: isSelected,
                            selectedColor:
                                settings.sageColor.withValues(alpha: 0.25),
                            backgroundColor: settings.surfaceColor,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? settings.sageColor
                                  : settings.textColor.withValues(alpha: 0.7),
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? settings.sageColor
                                  : settings.textColor.withValues(alpha: 0.1),
                            ),
                            onSelected: (_) {
                              if (settings.hapticEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              setState(() => _selectedFontFamily = f.key);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Font Size Slider
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Ukuran Huruf Arab",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: settings.textColor.withValues(alpha: 0.6),
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        "${_fontSize.toInt()} px",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: settings.sageColor,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _fontSize,
                    min: 22,
                    max: 36,
                    divisions: 7,
                    activeColor: settings.sageColor,
                    inactiveColor: settings.sageColor.withValues(alpha: 0.2),
                    onChanged: (val) {
                      setState(() => _fontSize = val);
                    },
                  ),
                ],
              ),
            ),
          ),

          // ── ACTION BUTTONS BAR ────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: settings.surfaceColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  // Salin Teks Button
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: _copyText,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text("Salin Teks"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: settings.textColor,
                        side: BorderSide(
                          color: settings.textColor.withValues(alpha: 0.2),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Bagikan Gambar Button (Strava Share)
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      onPressed: _isExporting ? null : _shareImage,
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.share_rounded,
                              size: 18, color: Colors.white),
                      label: Text(
                        _isExporting ? "Menyiapkan..." : "Bagikan Gambar",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: settings.sageColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    final settings = AppSettings();
    return Row(
      children: [
        Icon(icon, size: 14, color: settings.sageColor),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            color: settings.textColor.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final settings = AppSettings();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: settings.textColor,
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: settings.sageColor,
            onChanged: (val) {
              if (settings.hapticEnabled) HapticFeedback.selectionClick();
              onChanged(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildThemeTile(ShareCardTheme theme, bool isSelected) {
    final settings = AppSettings();
    return InkWell(
      onTap: () {
        if (settings.hapticEnabled) HapticFeedback.selectionClick();
        setState(() => _selectedThemeId = theme.id);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: settings.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? settings.sageColor
                : settings.textColor.withValues(alpha: 0.1),
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.solidColor,
                gradient: theme.gradient,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: theme.isTransparent
                  ? ClipOval(
                      child: CustomPaint(
                        painter: _CheckerboardPainter(squareSize: 4),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            Text(
              theme.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? settings.sageColor : settings.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Container pembungkus preview (dengan frame dan checkerboard jika transparan)
  Widget _buildPreviewContainer(ShareCardTheme theme) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Background checkerboard khusus mode transparan pada preview
            if (theme.isTransparent)
              Positioned.fill(
                child: CustomPaint(
                  painter: _CheckerboardPainter(squareSize: 12),
                ),
              ),

            // Card sesungguhnya yang ditangkap RepaintBoundary
            RepaintBoundary(
              key: _cardKey,
              child: _buildShareCardContent(theme),
            ),
          ],
        ),
      ),
    );
  }

  /// Konten visual Kartu Ayat yang akan diekspor sebagai gambar (ala Strava result)
  Widget _buildShareCardContent(ShareCardTheme theme) {
    final arabicNumber = _toArabicDigits(widget.verseNumber);
    final arabicStyle = AppSettings.getStyleForFont(
      _selectedFontFamily,
      baseStyle: TextStyle(
        fontSize: _fontSize,
        color: theme.textColor,
        height: 1.9,
        fontWeight: FontWeight.normal,
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 28),
      decoration: BoxDecoration(
        color: theme.isTransparent ? Colors.transparent : theme.solidColor,
        gradient: theme.isTransparent ? null : theme.gradient,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: _isCenterAligned
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        children: [
          // ── HEADER: SIMPLE SURAH REFERENCE e.g. (al anfal 8:30) ─────
          Text(
            "(${widget.surahName.toLowerCase()} ${widget.surahNumber}:${widget.verseNumber})",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
              color: theme.secondaryTextColor.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 22),

          // ── ARABIC VERSE TEXT WITH SPACED ORNAMENT ─────────────────
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: "${widget.arabText} ",
                  style: arabicStyle,
                ),
                TextSpan(
                  text: "\u00A0\u00A0﴿\u00A0$arabicNumber\u00A0﴾",
                  style: arabicStyle.copyWith(
                    color: theme.accentColor,
                    fontSize: _fontSize * 0.88,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            textAlign: _isCenterAligned ? TextAlign.center : TextAlign.right,
            textDirection: TextDirection.rtl,
          ),

          // ── TRANSLATION TEXT ──────────────────────────────────────────
          if (_showTranslation) ...[
            const SizedBox(height: 18),
            Container(
              width: 36,
              height: 2,
              decoration: BoxDecoration(
                color: theme.accentColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.translationText,
              textAlign: _isCenterAligned ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                fontSize: 13.5,
                color: theme.secondaryTextColor,
                height: 1.6,
                fontWeight: FontWeight.w400,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],

          // ── WATERMARK (KITA 46.2 AT BOTTOM) ──────────────────────────
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: theme.textColor.withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/kita462logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.auto_stories_rounded,
                        size: 13,
                        color: theme.accentColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "KITA 46.2",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      "Al-Qur'an & Ibadah Digital",
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w500,
                        color: theme.secondaryTextColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom painter untuk menggambar pola catur (checkerboard) transparan
class _CheckerboardPainter extends CustomPainter {
  final double squareSize;

  _CheckerboardPainter({this.squareSize = 8});

  @override
  void paint(Canvas canvas, Size size) {
    final lightPaint = Paint()..color = const Color(0xFF2C2F33);
    final darkPaint = Paint()..color = const Color(0xFF1E2124);

    final numRows = (size.height / squareSize).ceil();
    final numCols = (size.width / squareSize).ceil();

    for (int r = 0; r < numRows; r++) {
      for (int c = 0; c < numCols; c++) {
        final isEven = (r + c) % 2 == 0;
        final rect = Rect.fromLTWH(
          c * squareSize,
          r * squareSize,
          squareSize,
          squareSize,
        );
        canvas.drawRect(rect, isEven ? lightPaint : darkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

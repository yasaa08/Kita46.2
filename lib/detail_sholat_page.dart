import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'asmaul_husna_page.dart';
import 'quick_access_service.dart';
import 'utils/auth_guard.dart';
import 'theme/app_typography.dart';
import 'widgets/top_notification.dart';
import 'widgets/version_selector.dart';

class DetailSholatPage extends StatefulWidget {
  final Map<String, dynamic> sholatData;
  final List<Map<String, dynamic>> sholatList;
  final int currentIndex;

  const DetailSholatPage({
    super.key,
    required this.sholatData,
    this.sholatList = const [],
    this.currentIndex = 0,
  });

  @override
  State<DetailSholatPage> createState() => _DetailSholatPageState();
}

class _DetailSholatPageState extends State<DetailSholatPage> {
  final AppSettings _settings = AppSettings();
  final QuickAccessService _quickAccess = QuickAccessService();

  late final List<Map<String, dynamic>> _items;
  late int _currentIndex;
  late final PageController _pageController;
  final Map<int, int> _versionIndexByPage = {};

  Map<String, dynamic> get _currentSholat => _items[_currentIndex];

  String _quickAccessIdFor(Map<String, dynamic> sholat) {
    if (sholat['id'] != null) {
      return 'sholat_${sholat['id']}';
    }
    final title =
        (sholat['title'] ?? '').toString().toLowerCase().replaceAll(' ', '_');
    return 'sholat_$title';
  }

  List<Map<String, dynamic>> _extractRangkaian(Map<String, dynamic> sholat) {
    final raw = sholat['rangkaian'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> _copyCurrentSholat(ColorScheme colorScheme) async {
    final sholat = _currentSholat;
    final title = (sholat['title'] ?? 'Sholat Sunnah').toString();
    final rangkaian = _extractRangkaian(sholat);

    final buffer = StringBuffer(title);

    if (rangkaian.isNotEmpty) {
      final keutamaan = (sholat['keutamaan'] ?? '').toString().trim();
      final notes = (sholat['notes'] ?? '').toString().trim();
      if (keutamaan.isNotEmpty) buffer.write('\n\n$keutamaan');
      if (notes.isNotEmpty) buffer.write('\n\n$notes');

      for (int i = 0; i < rangkaian.length; i++) {
        final step = rangkaian[i];
        final stepNum = (step['urutan'] ?? (i + 1)).toString();
        final stepTitle = (step['title'] ?? '').toString().trim();
        final stepArabic = (step['arabic'] ?? '').toString().trim();
        final stepLatin = (step['latin'] ?? '').toString().trim();
        final stepRiwayatRaw = (step['riwayat_hadis'] ?? '').toString().trim();
        final stepRiwayat = stepRiwayatRaw == '-' ? '' : stepRiwayatRaw;
        final stepNotes = (step['notes'] ?? '').toString().trim();

        buffer.write('\n\n$stepNum. $stepTitle');
        if (stepArabic.isNotEmpty) buffer.write('\n$stepArabic');
        if (stepLatin.isNotEmpty) buffer.write('\n$stepLatin');
        if (stepRiwayat.isNotEmpty) buffer.write('\n($stepRiwayat)');
        if (stepNotes.isNotEmpty) buffer.write('\n$stepNotes');
      }
    } else {
      final arabicVersions =
          extractTextVersions((sholat['arabic'] ?? '').toString());
      final latinVersions =
          extractTextVersions((sholat['latin'] ?? '').toString());
      final terjemahanVersions =
          extractTextVersions((sholat['terjemahan'] ?? '').toString());
      final riwayatVersions =
          extractTextVersions((sholat['riwayat_hadis'] ?? '').toString());
      final notesVersions =
          extractTextVersions((sholat['notes'] ?? '').toString());

      final versionIndex = _versionIndexByPage[_currentIndex] ?? 0;
      final arabic = resolveVersionText(arabicVersions, versionIndex).trim();
      final latin = resolveVersionText(latinVersions, versionIndex).trim();
      final terjemahan =
          resolveVersionText(terjemahanVersions, versionIndex).trim();
      final riwayatRaw = resolveVersionText(
        riwayatVersions,
        versionIndex,
        fallbackToFirstWhenSingle: true,
      ).trim();
      final riwayat = riwayatRaw == '-' ? '' : riwayatRaw;
      final notes = resolveVersionText(
        notesVersions,
        versionIndex,
        fallbackToFirstWhenSingle: true,
      ).trim();

      if (arabic.isNotEmpty) buffer.write('\n\n$arabic');
      if (latin.isNotEmpty) buffer.write('\n\n$latin');
      if (terjemahan.isNotEmpty) buffer.write('\n\n"$terjemahan"');
      if (riwayat.isNotEmpty) buffer.write('\n\n$riwayat');
      if (notes.isNotEmpty) buffer.write('\n\n$notes');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (_settings.hapticEnabled) AppHaptics.light();
    if (!mounted) return;
    showTopNotification(
      context,
      'Bacaan disalin',
      bgColor: colorScheme.primary,
      icon: Icons.copy_rounded,
    );
  }

  Future<void> _toggleQuickAccess(ColorScheme colorScheme) async {
    if (!AuthGuard.requireLogin(context)) return;
    final sholat = _currentSholat;
    final title = (sholat['title'] ?? 'Sholat Sunnah').toString();
    final id = _quickAccessIdFor(sholat);
    final added = await _quickAccess.toggleItem(
      QuickAccessItem(
        id: id,
        title: title,
        type: 'sholat',
        data: sholat,
      ),
    );
    if (_settings.hapticEnabled) AppHaptics.light();
    if (!mounted) return;
    showTopNotification(
      context,
      added
          ? '$title disematkan di Akses Cepat'
          : '$title dihapus dari Akses Cepat',
      bgColor: colorScheme.primary,
      icon: added ? Icons.star_rounded : Icons.star_border_rounded,
    );
  }

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _quickAccess.addListener(_onSettingsChange);

    _items =
        widget.sholatList.isNotEmpty ? widget.sholatList : [widget.sholatData];
    _currentIndex = widget.sholatList.isNotEmpty
        ? widget.currentIndex.clamp(0, _items.length - 1)
        : 0;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _quickAccess.removeListener(_onSettingsChange);
    _pageController.dispose();
    super.dispose();
  }

  void _onSettingsChange() => setState(() {});

  Widget _buildRangkaianSection(
    BuildContext context,
    Map<String, dynamic> step,
    int index,
    int totalCount,
    ColorScheme colorScheme,
  ) {
    final int urutanNum =
        int.tryParse((step['urutan'] ?? '').toString()) ?? (index + 1);
    final String urutanLabel = urutanNum.toString().padLeft(2, '0');
    final String arabic = (step['arabic'] ?? '').toString().trim();
    final String latin = (step['latin'] ?? '').toString().trim();
    final String terjemahan = (step['terjemahan'] ?? '').toString().trim();
    final String keutamaan = (step['keutamaan'] ?? '').toString().trim();
    final String riwayatRaw = (step['riwayat_hadis'] ?? '').toString().trim();
    final String riwayat = riwayatRaw == '-' ? '' : riwayatRaw;
    final String notes = (step['notes'] ?? '').toString().trim();
    final bool isLast = index == totalCount - 1;
    final bool isAsmaulHusna = urutanNum == 10 ||
        (step['title'] ?? '').toString().toLowerCase().contains('asmaul husna');

    final bool isLongReading = arabic.length >= 200;
    final double arabicFontSize = isLongReading ? 23.0 : 27.0;
    final double arabicLineHeight = isLongReading ? 2.05 : 1.9;

    final Widget content = Padding(
      padding: EdgeInsets.only(
        top: index == 0 ? 4 : 24,
        bottom: isLast ? 8 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Nomor urut tipis editorial (tanpa lingkaran & tanpa judul item)
          Text(
            urutanLabel,
            style: AppTypography.label(
              size: 11.5,
              weight: FontWeight.w500,
              letterSpacing: 1.0,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.52),
            ),
          ),

          // Teks Arab (hanya jika tidak kosong)
          if (arabic.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              arabic,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: _settings.getArabicStyle(
                fontSize: arabicFontSize,
                color: colorScheme.onSurface,
                height: arabicLineHeight,
              ),
            ),
          ],

          // Transliterasi Latin (hanya jika tidak kosong)
          if (latin.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              latin,
              style: AppTypography.body(
                size: 13.5,
                weight: FontWeight.w500,
                color: colorScheme.primary,
                height: 1.6,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
          ],

          // Terjemahan (jika ada)
          if (terjemahan.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              terjemahan,
              style: AppTypography.body(
                size: 14,
                weight: FontWeight.w400,
                color: colorScheme.onSurface.withValues(alpha: 0.78),
                height: 1.6,
              ),
            ),
          ],

          // Keutamaan, catatan, & riwayat hadis dalam teks polos redup (tanpa pil/chip)
          if (keutamaan.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              keutamaan,
              style: AppTypography.body(
                size: 13,
                weight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
                height: 1.58,
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            SizedBox(height: keutamaan.isNotEmpty ? 6 : 12),
            Text(
              notes,
              style: AppTypography.body(
                size: 12.5,
                weight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.62),
                height: 1.55,
              ),
            ),
          ],
          if (riwayat.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              riwayat,
              style: AppTypography.body(
                size: 12,
                weight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.52),
                height: 1.45,
              ),
            ),
          ],

          // Tautan minimalis khusus urutan ke-10 (Asmaul Husna)
          if (isAsmaulHusna) ...[
            const SizedBox(height: 14),
            Text(
              'Buka Asmaul Husna →',
              style: AppTypography.label(
                size: 13,
                weight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isAsmaulHusna)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                if (_settings.hapticEnabled) AppHaptics.light();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AsmaulHusnaPage(),
                  ),
                );
              },
              child: content,
            ),
          )
        else
          content,
        if (!isLast)
          Divider(
            height: 1,
            thickness: 0.8,
            color: colorScheme.onSurface.withValues(alpha: 0.08),
          ),
      ],
    );
  }

  Widget _buildPageContent(
    BuildContext context,
    int pageIndex,
    ColorScheme colorScheme,
  ) {
    final sholat = _items[pageIndex];
    final String title = (sholat['title'] ?? 'Detail').toString();
    final List<Map<String, dynamic>> rangkaian = _extractRangkaian(sholat);
    final bool hasRangkaian = rangkaian.isNotEmpty;

    final arabicVersions =
        extractTextVersions((sholat['arabic'] ?? '').toString());
    final latinVersions =
        extractTextVersions((sholat['latin'] ?? '').toString());
    final terjemahanVersions =
        extractTextVersions((sholat['terjemahan'] ?? '').toString());
    final keutamaanVersions =
        extractTextVersions((sholat['keutamaan'] ?? '').toString());
    final riwayatVersions =
        extractTextVersions((sholat['riwayat_hadis'] ?? '').toString());
    final notesVersions =
        extractTextVersions((sholat['notes'] ?? '').toString());

    int maxVersionCount = [
      arabicVersions.length,
      latinVersions.length,
      terjemahanVersions.length,
      keutamaanVersions.length,
      riwayatVersions.length,
      notesVersions.length,
    ].fold(0, (a, b) => a > b ? a : b);
    if (maxVersionCount == 0) maxVersionCount = 1;

    final currentVersionIndex =
        (_versionIndexByPage[pageIndex] ?? 0).clamp(0, maxVersionCount - 1);

    final String arabic =
        resolveVersionText(arabicVersions, currentVersionIndex).trim();
    final String latin =
        resolveVersionText(latinVersions, currentVersionIndex).trim();
    final String terjemahan =
        resolveVersionText(terjemahanVersions, currentVersionIndex).trim();
    final String keutamaan = resolveVersionText(
      keutamaanVersions,
      currentVersionIndex,
      fallbackToFirstWhenSingle: true,
    ).trim();
    final String riwayatRaw = resolveVersionText(
      riwayatVersions,
      currentVersionIndex,
      fallbackToFirstWhenSingle: true,
    ).trim();
    final String riwayat = riwayatRaw == '-' ? '' : riwayatRaw;
    final String notes = resolveVersionText(
      notesVersions,
      currentVersionIndex,
      fallbackToFirstWhenSingle: true,
    ).trim();

    final bool isLongReading = arabic.length >= 200;
    final double arabicFontSize = isLongReading ? 24.0 : 30.0;
    final double arabicLineHeight = isLongReading ? 2.1 : 1.9;

    final bool hasFooterInfo =
        keutamaan.isNotEmpty || notes.isNotEmpty || riwayat.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Judul lengkap (Editorial Typography-First, tanpa maxLines)
          Text(
            title,
            textAlign: TextAlign.left,
            style: AppTypography.headline(
              size: 22,
              weight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.25,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),

          // Label kategori kecil
          Text(
            hasRangkaian
                ? 'SHOLAT SUNNAH • ${rangkaian.length} RANGKAIAN'
                : 'SHOLAT SUNNAH',
            textAlign: TextAlign.left,
            style: AppTypography.label(
              size: 11,
              weight: FontWeight.w700,
              letterSpacing: 0.9,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 20),

          if (hasRangkaian) ...[
            // Pengantar keutamaan & catatan di bagian atas
            if (keutamaan.isNotEmpty) ...[
              Text(
                keutamaan,
                style: AppTypography.body(
                  size: 14,
                  weight: FontWeight.w400,
                  color: colorScheme.onSurfaceVariant,
                  height: 1.6,
                ),
              ),
              if (notes.isNotEmpty) const SizedBox(height: 10),
            ],
            if (notes.isNotEmpty) ...[
              Text(
                notes,
                style: AppTypography.body(
                  size: 13,
                  weight: FontWeight.w400,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
                  height: 1.6,
                ),
              ),
            ],
            if (keutamaan.isNotEmpty || notes.isNotEmpty) ...[
              const SizedBox(height: 20),
              Divider(
                height: 1,
                thickness: 0.8,
                color: colorScheme.onSurface.withValues(alpha: 0.08),
              ),
              const SizedBox(height: 20),
            ],

            // Daftar seluruh item rangkaian secara mengalir (editorial)
            ...List.generate(
              rangkaian.length,
              (idx) => _buildRangkaianSection(
                context,
                rangkaian[idx],
                idx,
                rangkaian.length,
                colorScheme,
              ),
            ),
          ] else ...[
            const SizedBox(height: 4),
            VersionDropdownPill(
              maxVersionCount: maxVersionCount,
              currentVersionIndex: currentVersionIndex,
              hapticEnabled: _settings.hapticEnabled,
              onChanged: (v) =>
                  setState(() => _versionIndexByPage[pageIndex] = v),
            ),

            // Teks Arab (Font LPMQ Standar Kemenag, skala adaptif)
            if (arabic.isNotEmpty) ...[
              Text(
                arabic,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: _settings.getArabicStyle(
                  fontSize: arabicFontSize,
                  color: colorScheme.onSurface,
                  height: arabicLineHeight,
                ),
              ),
              if (latin.isNotEmpty || terjemahan.isNotEmpty)
                const SizedBox(height: 24),
            ],

            // Transliterasi Latin
            if (latin.isNotEmpty) ...[
              Text(
                latin,
                style: AppTypography.body(
                  size: 14,
                  weight: FontWeight.w500,
                  color: colorScheme.primary,
                  height: 1.6,
                ).copyWith(fontStyle: FontStyle.italic),
              ),
              if (terjemahan.isNotEmpty) const SizedBox(height: 16),
            ],

            // Terjemahan Bahasa Indonesia
            if (terjemahan.isNotEmpty) ...[
              Text(
                terjemahan,
                style: AppTypography.body(
                  size: 15,
                  weight: FontWeight.w400,
                  color: colorScheme.onSurface.withValues(alpha: 0.75),
                  height: 1.6,
                ),
              ),
            ],

            // Catatan, Keutamaan & Sumber Riwayat Editorial (tanpa kotak callout berikon)
            if (hasFooterInfo) ...[
              const SizedBox(height: 28),
              Divider(
                height: 1,
                thickness: 0.6,
                color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
              const SizedBox(height: 16),
              if (keutamaan.isNotEmpty) ...[
                Text(
                  keutamaan,
                  style: AppTypography.body(
                    size: 13.5,
                    weight: FontWeight.w400,
                    color: colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
                if (notes.isNotEmpty || riwayat.isNotEmpty)
                  const SizedBox(height: 14),
              ],
              if (notes.isNotEmpty) ...[
                Text(
                  notes,
                  style: AppTypography.body(
                    size: 13,
                    weight: FontWeight.w400,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
                    height: 1.6,
                  ),
                ),
                if (riwayat.isNotEmpty) const SizedBox(height: 14),
              ],
              if (riwayat.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(
                        riwayat.length > 55 ? 20 : 999,
                      ),
                    ),
                    child: Text(
                      riwayat,
                      style: AppTypography.body(
                        size: 12,
                        weight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ],

          // Tombol Salin minimalis di bagian paling bawah konten
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _copyCurrentSholat(colorScheme),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.68),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Salin',
                      style: AppTypography.label(
                        size: 13,
                        weight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    final bool hasMultiple = _items.length > 1;
    final bool isPinned =
        _quickAccess.hasItem(_quickAccessIdFor(_currentSholat));

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        centerTitle: true,
        title: hasMultiple
            ? Text(
                '${_currentIndex + 1} / ${_items.length}',
                style: AppTypography.label(
                  size: 14,
                  weight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            : null,
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: isPinned
                ? 'Hapus dari Akses Cepat'
                : 'Sematkan ke Akses Cepat',
            icon: Icon(
              isPinned ? Icons.star_rounded : Icons.star_border_rounded,
              size: 22,
              color:
                  isPinned ? colorScheme.primary : colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _toggleQuickAccess(colorScheme),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: _items.length,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);
        },
        itemBuilder: (context, index) =>
            _buildPageContent(context, index, colorScheme),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'app_settings.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
import 'murottal_page.dart';
import 'main.dart';
import 'theme/app_typography.dart';
import 'widgets/top_notification.dart';

class DownloadManagementPage extends StatefulWidget {
  const DownloadManagementPage({super.key});

  @override
  State<DownloadManagementPage> createState() => _DownloadManagementPageState();
}

class _DownloadManagementPageState extends State<DownloadManagementPage> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final AppSettings _settings = AppSettings();

  List<Map<String, dynamic>> _allDownloads = [];
  List<Map<String, dynamic>> _filteredDownloads = [];
  String _selectedQariFilter = 'all';
  int _totalSizeBytes = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onAudioStateChanged);
    _loadDownloads();
    _audioService.addListener(_onAudioStateChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onAudioStateChanged);
    _audioService.removeListener(_onAudioStateChanged);
    super.dispose();
  }

  void _onAudioStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDownloads() async {
    setState(() => _isLoading = true);
    final downloads = await _audioService.getAllDownloadedSurahs();
    final totalSize = await _audioService.getTotalDownloadSizeBytes();
    if (mounted) {
      setState(() {
        _allDownloads = downloads;
        _totalSizeBytes = totalSize;
        _applyFilter();
        _isLoading = false;
      });
    }
  }

  void _applyFilter() {
    if (_selectedQariFilter == 'all') {
      _filteredDownloads = List.from(_allDownloads);
    } else {
      _filteredDownloads = _allDownloads
          .where((item) => item['qariId'] == _selectedQariFilter)
          .toList();
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Set<String> get _availableQariIds {
    return _allDownloads.map((e) => e['qariId'] as String).toSet();
  }

  Future<void> _togglePlaySurah(Map<String, dynamic> item) async {
    if (AppSettings().hapticEnabled) AppHaptics.light();

    final surahNumber = item['surahNumber'] as int;
    final qariId = item['qariId'] as String;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';

    final isThisPlaying = _audioService.currentSurahNumber == surahNumber &&
        _audioService.selectedQari.id == qariId &&
        _audioService.isPlaying;

    if (isThisPlaying) {
      await _audioService.togglePlayPause();
      return;
    }

    final isThisCurrent = _audioService.currentSurahNumber == surahNumber &&
        _audioService.selectedQari.id == qariId;

    if (isThisCurrent) {
      await _audioService.togglePlayPause();
    } else {
      final qari = MurottalAudioService.availableQaris.firstWhere(
        (q) => q.id == qariId,
        orElse: () => MurottalAudioService.availableQaris[0],
      );

      _audioService.setQari(qari);
      await _audioService.playSurah(
        surahNumber: surahNumber,
        surahName: surahName,
        initialAyah: 1,
      );
    }
  }

  void _openFullPlayer(Map<String, dynamic> item) async {
    if (AppSettings().hapticEnabled) AppHaptics.light();

    final surahNumber = item['surahNumber'] as int;
    final qariId = item['qariId'] as String;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';

    final isThisCurrent = _audioService.currentSurahNumber == surahNumber &&
        _audioService.selectedQari.id == qariId;

    if (!isThisCurrent) {
      final qari = MurottalAudioService.availableQaris.firstWhere(
        (q) => q.id == qariId,
        orElse: () => MurottalAudioService.availableQaris[0],
      );
      _audioService.setQari(qari);
      await _audioService.playSurah(
        surahNumber: surahNumber,
        surahName: surahName,
        initialAyah: 1,
      );
    }

    if (mounted) {
      _audioService.setFullPlayerOpen(true);
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const MurottalPlayerView(),
          transitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: (_, animation, __, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 1.0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            );
          },
        ),
      );
    }
  }

  void _showDeleteConfirm(Map<String, dynamic> item) {
    if (AppSettings().hapticEnabled) AppHaptics.light();
    final surahNumber = item['surahNumber'] as int;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';
    final qariName = item['qariName'] as String;
    final qariId = item['qariId'] as String;
    final colorScheme = Theme.of(context).colorScheme;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Hapus Audio Offline?',
          style: AppTypography.title(
            size: 17,
            weight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        content: Text(
          'Audio $surahName ($qariName) akan dihapus dari penyimpanan HP. Kamu tetap bisa mendengarkannya saat online.',
          style: AppTypography.body(
            size: 13.5,
            color: colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
          FilledButton(
            onPressed: () async {
              await _audioService.deleteDownloadedSurahForQari(
                surahNumber,
                qariId,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _loadDownloads();
              if (mounted) {
                showTopNotification(
                  context,
                  'Audio $surahName berhasil dihapus',
                  icon: Icons.delete_outline_rounded,
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            child: const Text('Hapus',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showDeleteAllConfirm() {
    if (AppSettings().hapticEnabled) AppHaptics.light();
    final colorScheme = Theme.of(context).colorScheme;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Hapus Semua Unduhan?',
          style: AppTypography.title(
            size: 17,
            weight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        content: Text(
          'Semua (${_allDownloads.length} surah, ${_formatSize(_totalSizeBytes)}) murottal offline akan dihapus dari penyimpanan HP.',
          style: AppTypography.body(
            size: 13.5,
            color: colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
          FilledButton(
            onPressed: () async {
              await _audioService.deleteAllDownloads();
              if (ctx.mounted) Navigator.pop(ctx);
              _loadDownloads();
              if (mounted) {
                showTopNotification(
                  context,
                  'Semua audio unduhan berhasil dibersihkan',
                  icon: Icons.delete_sweep_rounded,
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            child: const Text('Hapus Semua',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Kelola Unduhan',
          style: AppTypography.title(
            size: 18,
            weight: FontWeight.w700,
            letterSpacing: -0.3,
            color: colorScheme.onSurface,
          ),
        ),
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        actions: [
          if (_allDownloads.isNotEmpty)
            IconButton(
              icon: Icon(
                Icons.delete_sweep_outlined,
                color: colorScheme.error,
                size: 22,
              ),
              onPressed: _showDeleteAllConfirm,
              tooltip: 'Hapus Semua Unduhan',
            ),
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 22,
            ),
            onPressed: _loadDownloads,
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: colorScheme.primary),
            )
          : _allDownloads.isEmpty
              ? _buildEmptyState(colorScheme)
              : _buildMainContent(colorScheme),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Belum ada audio terunduh',
              textAlign: TextAlign.center,
              style: AppTypography.title(
                size: 16,
                weight: FontWeight.w600,
                letterSpacing: -0.2,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Unduh surah di halaman Murottal untuk diputar offline',
              textAlign: TextAlign.center,
              style: AppTypography.body(
                size: 13,
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            Material(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  if (AppSettings().hapticEnabled) AppHaptics.light();
                  Navigator.pushReplacement(
                    context,
                    buildScaleFadeRoute(const MurottalPage()),
                  );
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                  child: Text(
                    'Buka Murottal',
                    style: AppTypography.label(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: colorScheme.onPrimary,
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

  Widget _buildMainContent(ColorScheme colorScheme) {
    final qariIds = _availableQariIds;

    return RefreshIndicator(
      onRefresh: _loadDownloads,
      color: colorScheme.primary,
      child: CustomScrollView(
        slivers: [
          // 1. Storage Overview Card (flat rounded editorial)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: _buildStorageCard(colorScheme),
            ),
          ),

          // 2. Qari Filter Pills (only if multiple qaris)
          if (qariIds.length > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: _buildQariFilterChips(qariIds, colorScheme),
              ),
            ),

          // 3. Single Section Label
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Text(
                'AUDIO TERUNDUH',
                style: AppTypography.label(
                  size: 11,
                  weight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                ),
              ),
            ),
          ),

          // 4. Borderless Downloaded Surahs List
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 90),
            sliver: SliverList.separated(
              itemCount: _filteredDownloads.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 64,
                endIndent: 20,
                color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
              itemBuilder: (context, index) =>
                  _buildSurahDownloadTile(_filteredDownloads[index], colorScheme),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorageCard(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PENYIMPANAN OFFLINE',
                  style: AppTypography.label(
                    size: 11,
                    weight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatSize(_totalSizeBytes),
                  style: AppTypography.headline(
                    size: 22,
                    weight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_allDownloads.length} surah siap diputar offline',
                  style: AppTypography.body(
                    size: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: colorScheme.error.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _showDeleteAllConfirm,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  'Hapus Semua',
                  style: AppTypography.label(
                    size: 12,
                    weight: FontWeight.w700,
                    color: colorScheme.error,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQariFilterChips(Set<String> qariIds, ColorScheme colorScheme) {
    Widget buildPill(String label, bool selected, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: selected ? colorScheme.primary : colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Text(
                label,
                style: AppTypography.label(
                  size: 12.5,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          buildPill('Semua', _selectedQariFilter == 'all', () {
            if (_selectedQariFilter == 'all') return;
            if (AppSettings().hapticEnabled) AppHaptics.selection();
            setState(() {
              _selectedQariFilter = 'all';
              _applyFilter();
            });
          }),
          ...qariIds.map((qId) {
            final qariInfo = MurottalAudioService.availableQaris.firstWhere(
              (q) => q.id == qId,
              orElse: () => QariInfo(
                  id: qId, name: qId, country: '', folder: '', avatar: ''),
            );
            final isSelected = _selectedQariFilter == qId;
            return buildPill(qariInfo.name.split(' ').first, isSelected, () {
              if (isSelected) return;
              if (AppSettings().hapticEnabled) AppHaptics.selection();
              setState(() {
                _selectedQariFilter = qId;
                _applyFilter();
              });
            });
          }),
        ],
      ),
    );
  }

  Widget _buildSurahDownloadTile(
      Map<String, dynamic> item, ColorScheme colorScheme) {
    final surahNumber = item['surahNumber'] as int;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';
    final qariId = item['qariId'] as String;
    final qariName = item['qariName'] as String;
    final fileCount = item['fileCount'] as int;
    final totalSize = item['totalSize'] as int;

    final isCurrent = _audioService.currentSurahNumber == surahNumber &&
        _audioService.selectedQari.id == qariId;
    final isPlaying = isCurrent && _audioService.isPlaying;

    return InkWell(
      onTap: () => _openFullPlayer(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                surahNumber.toString(),
                style: AppTypography.title(
                  size: 14,
                  weight: FontWeight.w600,
                  color: colorScheme.primary,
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
                    surahName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.title(
                      size: 16,
                      weight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: isCurrent
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$qariName • $fileCount ayat • ${_formatSize(totalSize)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      size: 12,
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: isPlaying
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _togglePlaySurah(item),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: isPlaying
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colorScheme.error.withValues(alpha: 0.8),
                size: 20,
              ),
              onPressed: () => _showDeleteConfirm(item),
            ),
          ],
        ),
      ),
    );
  }
}

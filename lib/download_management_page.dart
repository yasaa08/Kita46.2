import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_settings.dart';
import 'murottal_audio_service.dart';
import 'murottal_player_view.dart';
import 'murottal_page.dart';
import 'widgets/top_notification.dart';

class DownloadManagementPage extends StatefulWidget {
  const DownloadManagementPage({super.key});

  @override
  State<DownloadManagementPage> createState() => _DownloadManagementPageState();
}

class _DownloadManagementPageState extends State<DownloadManagementPage> {
  final MurottalAudioService _audioService = MurottalAudioService();
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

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
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();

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
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();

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
              ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            );
          },
        ),
      );
    }
  }

  void _showDeleteConfirm(Map<String, dynamic> item) {
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
    final surahNumber = item['surahNumber'] as int;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';
    final qariName = item['qariName'] as String;
    final qariId = item['qariId'] as String;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Hapus Audio Offline?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textColor),
              ),
            ),
          ],
        ),
        content: Text(
          'Audio $surahName ($qariName) akan dihapus dari penyimpanan HP. Kamu tetap bisa mendengarkannya saat online.',
          style: TextStyle(color: textColor.withOpacity(0.75), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Batal', style: TextStyle(color: textColor.withOpacity(0.5))),
          ),
          FilledButton(
            onPressed: () async {
              await _audioService.deleteDownloadedSurahForQari(
                surahNumber,
                qariId,
              );
              if (context.mounted) Navigator.pop(context);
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
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Hapus', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showDeleteAllConfirm() {
    if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Hapus Semua Unduhan?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textColor),
              ),
            ),
          ],
        ),
        content: Text(
          'Semua (${_allDownloads.length} surat, ${_formatSize(_totalSizeBytes)}) murottal offline akan dihapus dari HP kamu.',
          style: TextStyle(color: textColor.withOpacity(0.75), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Batal', style: TextStyle(color: textColor.withOpacity(0.5))),
          ),
          FilledButton(
            onPressed: () async {
              await _audioService.deleteAllDownloads();
              if (context.mounted) Navigator.pop(context);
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
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Hapus Semua', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Kelola Unduhan Murottal',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
        ),
        backgroundColor: bgColor,
        foregroundColor: textColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        actions: [
          if (_allDownloads.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent, size: 22),
              onPressed: _showDeleteAllConfirm,
              tooltip: 'Hapus Semua Unduhan',
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: _loadDownloads,
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: sageColor))
          : _allDownloads.isEmpty
              ? _buildEmptyState()
              : _buildMainContent(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: surfaceColor,
                shape: BoxShape.circle,
                border: Border.all(color: sageColor.withOpacity(0.2)),
              ),
              child: Icon(
                Icons.cloud_download_outlined,
                color: sageColor.withOpacity(0.6),
                size: 48,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Belum Ada Audio Terunduh',
              style: TextStyle(
                color: textColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Unduh murottal dari halaman Murottal\nagar bisa didengarkan tanpa koneksi internet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textColor.withOpacity(0.55),
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () {
                if (AppSettings().hapticEnabled) HapticFeedback.lightImpact();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const MurottalPage()),
                );
              },
              icon: const Icon(Icons.headphones_rounded, size: 20),
              label: const Text('Buka Halaman Murottal', style: TextStyle(fontWeight: FontWeight.bold)),
              style: FilledButton.styleFrom(
                backgroundColor: sageColor,
                foregroundColor: bgColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    final qariIds = _availableQariIds;

    return RefreshIndicator(
      onRefresh: _loadDownloads,
      color: sageColor,
      backgroundColor: surfaceColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 90),
        children: [
          // 1. Storage Overview Card
          _buildStorageCard(),

          const SizedBox(height: 18),

          // 2. Qari Filter Chips (only if multiple qaris)
          if (qariIds.length > 1) ...[
            _buildQariFilterChips(qariIds),
            const SizedBox(height: 14),
          ],

          // 3. Section Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'DAFTAR SURAT TERUNDUH',
                  style: TextStyle(
                    color: textColor.withOpacity(0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '${_filteredDownloads.length} Surat',
                  style: TextStyle(
                    color: sageColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 4. Downloaded Surahs List
          ..._filteredDownloads.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return _buildSurahDownloadTile(item, index);
          }),
        ],
      ),
    );
  }

  Widget _buildStorageCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: sageColor.withOpacity(0.25), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: sageColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: sageColor.withOpacity(0.3)),
            ),
            child: Icon(Icons.storage_rounded, color: sageColor, size: 26),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Penyimpanan Offline',
                  style: TextStyle(
                    color: textColor.withOpacity(0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatSize(_totalSizeBytes),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_allDownloads.length} Surat siap diputar offline',
                  style: TextStyle(
                    color: sageColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: _showDeleteAllConfirm,
            icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent),
            label: const Text('Hapus', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
            style: TextButton.styleFrom(
              backgroundColor: Colors.redAccent.withOpacity(0.1),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.05);
  }

  Widget _buildQariFilterChips(Set<String> qariIds) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: Text('Semua (${_allDownloads.length})'),
            selected: _selectedQariFilter == 'all',
            onSelected: (selected) {
              if (selected) {
                if (AppSettings().hapticEnabled) HapticFeedback.selectionClick();
                setState(() {
                  _selectedQariFilter = 'all';
                  _applyFilter();
                });
              }
            },
            selectedColor: sageColor,
            backgroundColor: surfaceColor,
            labelStyle: TextStyle(
              color: _selectedQariFilter == 'all' ? bgColor : textColor,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            side: BorderSide(color: sageColor.withOpacity(0.2)),
          ),
          const SizedBox(width: 8),
          ...qariIds.map((qId) {
            final qariInfo = MurottalAudioService.availableQaris.firstWhere(
              (q) => q.id == qId,
              orElse: () => QariInfo(id: qId, name: qId, country: '', folder: '', avatar: ''),
            );
            final count = _allDownloads.where((e) => e['qariId'] == qId).length;
            final isSelected = _selectedQariFilter == qId;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${qariInfo.name.split(' ').first} ($count)'),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) {
                    if (AppSettings().hapticEnabled) HapticFeedback.selectionClick();
                    setState(() {
                      _selectedQariFilter = qId;
                      _applyFilter();
                    });
                  }
                },
                selectedColor: sageColor,
                backgroundColor: surfaceColor,
                labelStyle: TextStyle(
                  color: isSelected ? bgColor : textColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                side: BorderSide(color: sageColor.withOpacity(0.2)),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSurahDownloadTile(Map<String, dynamic> item, int index) {
    final surahNumber = item['surahNumber'] as int;
    final surahName = item['surahName'] as String? ?? 'Surah $surahNumber';
    final qariId = item['qariId'] as String;
    final qariName = item['qariName'] as String;
    final qariCountry = item['qariCountry'] as String;
    final fileCount = item['fileCount'] as int;
    final totalSize = item['totalSize'] as int;

    final isCurrent = _audioService.currentSurahNumber == surahNumber &&
        _audioService.selectedQari.id == qariId;
    final isPlaying = isCurrent && _audioService.isPlaying;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isCurrent ? surfaceColor : surfaceColor.withOpacity(0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrent ? sageColor.withOpacity(0.6) : textColor.withOpacity(0.08),
          width: isCurrent ? 1.4 : 0.8,
        ),
        boxShadow: isCurrent
            ? [
                BoxShadow(
                  color: sageColor.withOpacity(0.15),
                  blurRadius: 14,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openFullPlayer(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Surah Number Badge
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isCurrent ? sageColor : sageColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: isPlaying
                        ? Icon(Icons.graphic_eq_rounded,
                            color: _settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white,
                            size: 22)
                        : Text(
                            surahNumber.toString(),
                            style: TextStyle(
                              color: isCurrent
                                  ? (_settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white)
                                  : sageColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),

                // Surah & Qari Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              surahName,
                              style: TextStyle(
                                color: isCurrent ? sageColor : textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: sageColor.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Offline',
                              style: TextStyle(
                                color: sageColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.person_rounded, size: 12, color: textColor.withOpacity(0.4)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '$qariName${qariCountry.isNotEmpty ? ' ($qariCountry)' : ''}',
                              style: TextStyle(
                                color: textColor.withOpacity(0.55),
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.audiotrack_rounded, size: 11, color: textColor.withOpacity(0.4)),
                          const SizedBox(width: 3),
                          Text(
                            '$fileCount ayat',
                            style: TextStyle(
                              color: textColor.withOpacity(0.45),
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.storage_rounded, size: 11, color: textColor.withOpacity(0.4)),
                          const SizedBox(width: 3),
                          Text(
                            _formatSize(totalSize),
                            style: TextStyle(
                              color: textColor.withOpacity(0.45),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Play / Pause Action Button
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isCurrent ? sageColor : surfaceColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isCurrent ? Colors.transparent : sageColor.withOpacity(0.3),
                    ),
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: isCurrent
                          ? (_settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white)
                          : sageColor,
                      size: 24,
                    ),
                    onPressed: () => _togglePlaySurah(item),
                  ),
                ),
                const SizedBox(width: 6),

                // Delete Button
                IconButton(
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent.withOpacity(0.75),
                    size: 21,
                  ),
                  onPressed: () => _showDeleteConfirm(item),
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 250.ms, delay: (index * 35).clamp(0, 300).ms).slideX(begin: 0.08);
  }
}
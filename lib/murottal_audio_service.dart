import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

class QariInfo {
  final String id;
  final String name;
  final String country;
  final String folder;
  final String avatar;

  const QariInfo({
    required this.id,
    required this.name,
    required this.country,
    required this.folder,
    required this.avatar,
  });
}

enum MurottalLoopMode {
  off,
  loopSurah,
  loopAyah,
}

class MurottalAudioService extends ChangeNotifier {
  static final MurottalAudioService _instance = MurottalAudioService._internal();
  factory MurottalAudioService() => _instance;

  MurottalAudioService._internal() {
    _checkDownloadedSurahs();
    _ensureSurahNamesLoaded();
  }

  static final Map<int, String> _cachedSurahNames = {};

  Future<void> _ensureSurahNamesLoaded() async {
    if (_cachedSurahNames.isNotEmpty) return;
    try {
      final listStr = await rootBundle.loadString('assets/list_surah.json');
      final List<dynamic> list = json.decode(listStr);
      for (var item in list) {
        final n = item['number'] as int?;
        final name = item['name'] as String?;
        if (n != null && name != null) _cachedSurahNames[n] = name;
      }
    } catch (_) {}
  }

  String getSurahNameByNumber(int number) {
    return _cachedSurahNames[number] ?? 'Surah $number';
  }

  AudioPlayer? _player;
  bool _initialized = false;
  bool _isAutoAdvancing = false;
  String? lastError;

  // Available Qaris
  static const List<QariInfo> availableQaris = [
    QariInfo(id: 'alafasy', name: 'Mishary Rashid Alafasy', country: 'Kuwait', folder: 'Alafasy_128kbps', avatar: ''),
    QariInfo(id: 'sudais', name: 'Abdurrahman As-Sudais', country: 'Makkah', folder: 'Abdurrahmaan_As-Sudais_192kbps', avatar: ''),
    QariInfo(id: 'ghamadi', name: 'Saad Al-Ghamdi', country: 'Madinah', folder: 'Ghamadi_40kbps', avatar: ''),
    QariInfo(id: 'husary', name: 'Mahmoud Khalil Al-Husary', country: 'Mesir', folder: 'Husary_128kbps', avatar: ''),
    QariInfo(id: 'shatri', name: 'Abu Bakr Al-Shatri', country: 'Jeddah', folder: 'Abu_Bakr_Ash-Shaatree_128kbps', avatar: ''),
    QariInfo(id: 'muaiqly', name: 'Maher Al-Muaiqly', country: 'Makkah', folder: 'MaherAlMuaiqly128kbps', avatar: ''),
  ];

  QariInfo _selectedQari = availableQaris[0];
  QariInfo get selectedQari => _selectedQari;

  int _currentSurahNumber = 0;
  int get currentSurahNumber => _currentSurahNumber;

  String _currentSurahName = '';
  String get currentSurahName => _currentSurahName;

  int _currentAyahNumber = 1;
  int get currentAyahNumber => _currentAyahNumber;

  int _totalAyahs = 0;
  int get totalAyahs => _totalAyahs;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _isBuffering = false;
  bool get isBuffering => _isBuffering;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = Duration.zero;
  Duration get duration => _duration;

  MurottalLoopMode _loopMode = MurottalLoopMode.off;
  MurottalLoopMode get loopMode => _loopMode;

  double _playbackSpeed = 1.0;
  double get playbackSpeed => _playbackSpeed;

  List<Map<String, dynamic>> _activeSurahAyahs = [];
  List<Map<String, dynamic>> get activeSurahAyahs => _activeSurahAyahs;

  final Map<int, double> _downloadProgress = {};
  Map<int, double> get downloadProgress => _downloadProgress;

  final Set<int> _downloadedSurahs = {};
  Set<int> get downloadedSurahs => _downloadedSurahs;

  Timer? _sleepTimer;
  int? _sleepTimerMinutes;
  int? get sleepTimerMinutes => _sleepTimerMinutes;

  bool _isFullPlayerOpen = false;
  bool get isFullPlayerOpen => _isFullPlayerOpen;

  void setFullPlayerOpen(bool value) {
    if (_isFullPlayerOpen != value) {
      _isFullPlayerOpen = value;
      notifyListeners();
    }
  }

  StreamSubscription? _playerStateSub;
  StreamSubscription? _positionSub;
  StreamSubscription? _durationSub;
  StreamSubscription? _indexSub;

  Future<AudioPlayer> _getPlayer() async {
    if (_player != null) return _player!;
    _player = AudioPlayer();

    // Configure audio session for music playback
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.duckOthers,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        avAudioSessionRouteSharingPolicy: AVAudioSessionRouteSharingPolicy.defaultPolicy,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.music,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: true,
      ));
    } catch (e) {
      debugPrint('[Murottal] AudioSession error: $e');
    }

    // Listen to player state
    _playerStateSub = _player!.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      _isBuffering = state.processingState == ProcessingState.buffering ||
          state.processingState == ProcessingState.loading;

      if (state.processingState == ProcessingState.completed) {
        _onPlaybackCompleted();
      }
      notifyListeners();
    });

    // Listen to playback errors
    _player!.playbackEventStream.listen(
      (event) {},
      onError: (Object e, StackTrace st) {
        lastError = 'Playback error: $e';
        debugPrint('[Murottal] $lastError');
        notifyListeners();
      },
    );

    // Listen to current index (for verse tracking)
    _indexSub = _player!.currentIndexStream.listen((index) {
      if (index != null && index >= 0) {
        _currentAyahNumber = index + 1;
        notifyListeners();
      }
    });

    // Listen to position
    _positionSub = _player!.positionStream.listen((pos) {
      _position = pos;
      notifyListeners();
    });

    // Listen to duration
    _durationSub = _player!.durationStream.listen((dur) {
      _duration = dur ?? Duration.zero;
      notifyListeners();
    });

    _initialized = true;
    return _player!;
  }

  void setQari(QariInfo qari) {
    if (_selectedQari.id != qari.id) {
      _selectedQari = qari;
      _checkDownloadedSurahs();
      notifyListeners();
      if (_currentSurahNumber > 0 && _isPlaying) {
        playSurah(
          surahNumber: _currentSurahNumber,
          surahName: _currentSurahName,
          initialAyah: _currentAyahNumber,
        );
      }
    }
  }

  String getAyahAudioUrl(int surah, int ayah, [QariInfo? qari]) {
    final targetQari = qari ?? _selectedQari;
    final sStr = surah.toString().padLeft(3, '0');
    final aStr = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/${targetQari.folder}/$sStr$aStr.mp3';
  }

  Future<File> _getLocalAyahFile(int surah, int ayah, [QariInfo? qari]) async {
    final targetQari = qari ?? _selectedQari;
    final dir = await getApplicationDocumentsDirectory();
    final sStr = surah.toString().padLeft(3, '0');
    final aStr = ayah.toString().padLeft(3, '0');
    return File('${dir.path}/murottal/${targetQari.id}/$sStr/$sStr$aStr.mp3');
  }

  Future<void> _checkDownloadedSurahs() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final qariDir = Directory('${dir.path}/murottal/${_selectedQari.id}');
      _downloadedSurahs.clear();
      if (await qariDir.exists()) {
        for (var entity in qariDir.listSync()) {
          if (entity is Directory) {
            final name = entity.path.split(Platform.pathSeparator).last;
            final sNum = int.tryParse(name);
            if (sNum != null) {
              final files = entity.listSync().whereType<File>().toList();
              if (files.isNotEmpty) {
                _downloadedSurahs.add(sNum);
              }
            }
          }
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[Murottal] checkDownloadedSurahs error: $e');
    }
  }

  Future<int> _fetchTotalAyahsForSurah(int surahNumber) async {
    try {
      final jsonStr = await rootBundle.loadString('assets/surah/$surahNumber.json');
      final data = json.decode(jsonStr) as Map<String, dynamic>;
      final surahData = data[surahNumber.toString()] as Map<String, dynamic>? ?? {};
      final textMap = surahData['text'] as Map<String, dynamic>? ?? {};
      return int.tryParse(surahData['number_of_ayah']?.toString() ?? '0') ?? textMap.length;
    } catch (_) {
      try {
        final listStr = await rootBundle.loadString('assets/list_surah.json');
        final List<dynamic> list = json.decode(listStr);
        final found = list.firstWhere((e) => e['number'] == surahNumber, orElse: () => null);
        if (found != null && found['numberOfAyahs'] != null) {
          return found['numberOfAyahs'] as int;
        }
      } catch (_) {}
    }
    return 7;
  }

  Future<void> _loadSurahData(int surahNumber) async {
    try {
      final jsonStr = await rootBundle.loadString('assets/surah/$surahNumber.json');
      final data = json.decode(jsonStr) as Map<String, dynamic>;
      final surahData = data[surahNumber.toString()] as Map<String, dynamic>? ?? {};
      final textMap = surahData['text'] as Map<String, dynamic>? ?? {};
      final transMap = (surahData['translations']?['id']?['text'] as Map<String, dynamic>?) ?? {};

      _totalAyahs = int.tryParse(surahData['number_of_ayah']?.toString() ?? '0') ?? textMap.length;
      _currentSurahName = surahData['name_latin'] ?? 'Surah $surahNumber';

      _activeSurahAyahs = [];
      for (int i = 1; i <= _totalAyahs; i++) {
        _activeSurahAyahs.add({
          'ayah': i,
          'arab': textMap[i.toString()] ?? '',
          'translation': transMap[i.toString()] ?? '',
        });
      }
    } catch (e) {
      lastError = 'Load surah data error: $e';
      debugPrint('[Murottal] $lastError');
    }
  }

  /// Main play method with offline & local file prioritization
  Future<void> playSurah({
    required int surahNumber,
    required String surahName,
    int initialAyah = 1,
  }) async {
    lastError = null;
    _currentSurahNumber = surahNumber;
    _currentSurahName = surahName;
    _currentAyahNumber = initialAyah;
    _isBuffering = true;
    notifyListeners();

    debugPrint('[Murottal] playSurah: #$surahNumber ($surahName) ayah=$initialAyah qari=${_selectedQari.folder}');

    await _loadSurahData(surahNumber);

    if (_totalAyahs <= 0) {
      lastError = 'Data surat tidak ditemukan (0 ayat)';
      _isBuffering = false;
      notifyListeners();
      return;
    }

    final online = await isOnline();

    try {
      final player = await _getPlayer();

      // Build audio sources — tagged with MediaItem for system lockscreen/notification controls
      final audioSources = <AudioSource>[];
      bool allFilesLocal = true;

      for (int i = 1; i <= _totalAyahs; i++) {
        final mediaItem = MediaItem(
          id: '${surahNumber}_$i',
          album: 'Surah $surahName',
          title: '$surahName • Ayat $i',
          artist: _selectedQari.name,
          artUri: Uri.parse('asset:///assets/images/masjid/masjid1_malam.jpg'),
        );

        bool usedLocal = false;
        try {
          final localFile = await _getLocalAyahFile(surahNumber, i);
          if (await localFile.exists() && (await localFile.length()) > 500) {
            audioSources.add(AudioSource.file(localFile.path, tag: mediaItem));
            usedLocal = true;
          }
        } catch (_) {}

        if (!usedLocal) {
          allFilesLocal = false;
          if (!online) {
            lastError = 'Audio ayat $i belum diunduh untuk mode offline.';
            _isBuffering = false;
            notifyListeners();
            return;
          }
          final url = getAyahAudioUrl(surahNumber, i);
          audioSources.add(AudioSource.uri(Uri.parse(url), tag: mediaItem));
        }
      }

      debugPrint('[Murottal] Built ${audioSources.length} audio sources (All local: $allFilesLocal)');

      final playlist = ConcatenatingAudioSource(
        useLazyPreparation: true,
        children: audioSources,
      );

      // Stop any current playback
      await player.stop();

      // Set the audio source
      final initialIdx = (initialAyah - 1).clamp(0, audioSources.length - 1);
      await player.setAudioSource(
        playlist,
        initialIndex: initialIdx,
        initialPosition: Duration.zero,
      );

      // Set speed, volume, and loop mode
      await player.setSpeed(_playbackSpeed);
      await player.setVolume(1.0);
      await player.setLoopMode(_justAudioLoopMode);

      // Start playback
      unawaited(player.play());
      debugPrint('[Murottal] play() started successfully');

    } catch (e, st) {
      lastError = 'Gagal memutar audio: $e';
      debugPrint('[Murottal] ERROR in playSurah: $e\n$st');
      _isBuffering = false;
      notifyListeners();
    }
  }

  LoopMode get _justAudioLoopMode {
    switch (_loopMode) {
      case MurottalLoopMode.off:
        return LoopMode.off;
      case MurottalLoopMode.loopSurah:
        return LoopMode.all;
      case MurottalLoopMode.loopAyah:
        return LoopMode.one;
    }
  }

  Future<void> jumpToAyah(int ayahNumber) async {
    if (ayahNumber < 1 || ayahNumber > _totalAyahs) return;
    _currentAyahNumber = ayahNumber;
    notifyListeners();

    try {
      final player = await _getPlayer();
      if (player.audioSource == null) {
        await playSurah(
          surahNumber: _currentSurahNumber,
          surahName: _currentSurahName,
          initialAyah: ayahNumber,
        );
      } else {
        await player.seek(Duration.zero, index: ayahNumber - 1);
        if (!player.playing) {
          unawaited(player.play());
        }
      }
    } catch (e) {
      lastError = 'Jump error: $e';
      debugPrint('[Murottal] $lastError');
    }
  }

  Future<void> togglePlayPause() async {
    try {
      final player = await _getPlayer();
      if (player.playing) {
        await player.pause();
      } else {
        if (player.audioSource == null && _currentSurahNumber > 0) {
          await playSurah(
            surahNumber: _currentSurahNumber,
            surahName: _currentSurahName,
            initialAyah: _currentAyahNumber,
          );
        } else {
          unawaited(player.play());
        }
      }
    } catch (e) {
      lastError = 'Toggle error: $e';
      debugPrint('[Murottal] $lastError');
    }
  }

  Future<void> stop() async {
    try {
      _isPlaying = false;
      _currentSurahNumber = 0;
      _currentSurahName = '';
      _currentAyahNumber = 1;
      _totalAyahs = 0;
      notifyListeners();
      if (_player != null) {
        await _player!.stop();
      }
    } catch (e) {
      debugPrint('[Murottal] Stop error: $e');
    }
  }

  void _onPlaybackCompleted() {
    if (_loopMode != MurottalLoopMode.off) {
      _isPlaying = false;
      notifyListeners();
      return;
    }

    if (_isAutoAdvancing) return;
    _isAutoAdvancing = true;

    Future.microtask(() async {
      try {
        if (_currentSurahNumber > 0 && _currentSurahNumber < 114) {
          debugPrint('[Murottal] Surah $_currentSurahNumber completed -> Advancing to Surah ${_currentSurahNumber + 1}');
          await playNextSurah();
        } else {
          _isPlaying = false;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('[Murottal] Auto advance error: $e');
        _isPlaying = false;
        notifyListeners();
      } finally {
        _isAutoAdvancing = false;
      }
    });
  }

  Future<void> playNextSurah() async {
    if (_currentSurahNumber <= 0) return;
    final nextNumber = _currentSurahNumber + 1;
    if (nextNumber > 114) {
      _isPlaying = false;
      notifyListeners();
      return;
    }
    await _ensureSurahNamesLoaded();
    final nextName = getSurahNameByNumber(nextNumber);
    await playSurah(
      surahNumber: nextNumber,
      surahName: nextName,
      initialAyah: 1,
    );
  }

  Future<void> playPreviousSurah() async {
    if (_currentSurahNumber <= 1) return;
    final prevNumber = _currentSurahNumber - 1;
    await _ensureSurahNamesLoaded();
    final prevName = getSurahNameByNumber(prevNumber);
    await playSurah(
      surahNumber: prevNumber,
      surahName: prevName,
      initialAyah: 1,
    );
  }

  Future<void> nextAyah() async {
    final player = await _getPlayer();
    if (player.hasNext) {
      await player.seekToNext();
    } else {
      // Last ayah in surah reached -> play next surah
      await playNextSurah();
    }
  }

  Future<void> previousAyah() async {
    final player = await _getPlayer();
    if (_position.inSeconds > 2) {
      await player.seek(Duration.zero);
      return;
    }
    if (player.hasPrevious) {
      await player.seekToPrevious();
    } else {
      // At first ayah -> play previous surah
      await playPreviousSurah();
    }
  }

  Future<void> seek(Duration pos) async {
    final player = await _getPlayer();
    await player.seek(pos);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed;
    final player = await _getPlayer();
    await player.setSpeed(speed);
    notifyListeners();
  }

  Future<void> setLoopMode(MurottalLoopMode mode) async {
    _loopMode = mode;
    notifyListeners();
    try {
      if (_player != null) {
        await _player!.setLoopMode(_justAudioLoopMode);
      }
    } catch (e) {
      debugPrint('[Murottal] Error syncing loop mode: $e');
    }
  }

  Future<void> toggleLoopMode() async {
    MurottalLoopMode nextMode;
    switch (_loopMode) {
      case MurottalLoopMode.off:
        nextMode = MurottalLoopMode.loopSurah;
        break;
      case MurottalLoopMode.loopSurah:
        nextMode = MurottalLoopMode.loopAyah;
        break;
      case MurottalLoopMode.loopAyah:
        nextMode = MurottalLoopMode.off;
        break;
    }
    await setLoopMode(nextMode);
  }

  /// High-speed Concurrent Downloader with retry & progress tracking
  Future<void> downloadSurah(
    int surahNumber, [
    int? numberOfAyahs,
    QariInfo? qari,
  ]) async {
    if (_downloadProgress.containsKey(surahNumber)) return;

    final targetQari = qari ?? _selectedQari;
    int totalAyahCount = numberOfAyahs ?? 0;
    if (totalAyahCount <= 0) {
      totalAyahCount = await _fetchTotalAyahsForSurah(surahNumber);
    }

    _downloadProgress[surahNumber] = 0.01;
    notifyListeners();

    late final Directory targetDir;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final sStr = surahNumber.toString().padLeft(3, '0');
      targetDir = Directory('${dir.path}/murottal/${targetQari.id}/$sStr');
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
    } catch (e) {
      debugPrint('[Murottal] Storage directory error: $e');
      lastError = 'Download gagal: Penyimpanan HP tidak dapat diakses.';
      _downloadProgress.remove(surahNumber);
      notifyListeners();
      return;
    }

    final client = http.Client();
    int completedCount = 0;
    bool hasFailedAyah = false;

    try {
      // Download in parallel batches of 4 for maximum speed
      const batchSize = 4;
      final ayahIndices = List.generate(totalAyahCount, (i) => i + 1);

      for (int b = 0; b < ayahIndices.length; b += batchSize) {
        final currentBatch = ayahIndices.sublist(
          b,
          (b + batchSize > ayahIndices.length) ? ayahIndices.length : b + batchSize,
        );

        await Future.wait(currentBatch.map((ayahNum) async {
          final sStr = surahNumber.toString().padLeft(3, '0');
          final aStr = ayahNum.toString().padLeft(3, '0');
          final file = File('${targetDir.path}/$sStr$aStr.mp3');

          if (await file.exists() && (await file.length()) > 500) {
            completedCount++;
            return;
          }

          // Retry logic (up to 2 attempts)
          bool downloaded = false;
          final url = getAyahAudioUrl(surahNumber, ayahNum, targetQari);

          for (int attempt = 0; attempt < 2 && !downloaded; attempt++) {
            try {
              final response = await client
                  .get(Uri.parse(url))
                  .timeout(const Duration(seconds: 15));

              if (response.statusCode == 200 && response.bodyBytes.length > 500) {
                await file.writeAsBytes(response.bodyBytes);
                downloaded = true;
                completedCount++;
              }
            } catch (e) {
              debugPrint('[Murottal] Attempt $attempt failed for ayah $ayahNum: $e');
              if (attempt == 1) hasFailedAyah = true;
            }
          }
        }));

        _downloadProgress[surahNumber] = (completedCount / totalAyahCount).clamp(0.01, 0.99);
        notifyListeners();
      }

      client.close();
      _downloadProgress.remove(surahNumber);

      if (hasFailedAyah && completedCount < totalAyahCount) {
        lastError = 'Beberapa ayat gagal diunduh. Periksa koneksi internet.';
      } else {
        if (targetQari.id == _selectedQari.id) {
          _downloadedSurahs.add(surahNumber);
        }
      }
      notifyListeners();
    } catch (e) {
      client.close();
      debugPrint('[Murottal] Download error: $e');
      lastError = 'Download terhenti: $e';
      _downloadProgress.remove(surahNumber);
      notifyListeners();
    }
  }

  Future<void> deleteDownloadedSurah(int surahNumber, [String? qariId]) async {
    try {
      final targetQariId = qariId ?? _selectedQari.id;
      final dir = await getApplicationDocumentsDirectory();
      final sStr = surahNumber.toString().padLeft(3, '0');
      final targetDir = Directory('${dir.path}/murottal/$targetQariId/$sStr');
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      if (targetQariId == _selectedQari.id) {
        _downloadedSurahs.remove(surahNumber);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[Murottal] Delete error: $e');
    }
  }

  /// Delete all downloaded audio files across all qaris
  Future<void> deleteAllDownloads() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final murottalDir = Directory('${dir.path}/murottal');
      if (await murottalDir.exists()) {
        await murottalDir.delete(recursive: true);
      }
      _downloadedSurahs.clear();
      notifyListeners();
    } catch (e) {
      debugPrint('[Murottal] Delete all error: $e');
    }
  }

  /// Total size of all downloaded murottal files in bytes
  Future<int> getTotalDownloadSizeBytes() async {
    int totalBytes = 0;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final murottalDir = Directory('${dir.path}/murottal');
      if (!await murottalDir.exists()) return 0;

      for (var entity in murottalDir.listSync(recursive: true)) {
        if (entity is File) {
          totalBytes += await entity.length();
        }
      }
    } catch (e) {
      debugPrint('[Murottal] Get total size error: $e');
    }
    return totalBytes;
  }

  /// Get all downloaded surahs across all qaris with metadata
  Future<List<Map<String, dynamic>>> getAllDownloadedSurahs() async {
    final List<Map<String, dynamic>> result = [];
    try {
      final dir = await getApplicationDocumentsDirectory();
      final murottalDir = Directory('${dir.path}/murottal');
      if (!await murottalDir.exists()) return result;

      // Load surah name list
      Map<int, String> surahNames = {};
      try {
        final listStr = await rootBundle.loadString('assets/list_surah.json');
        final List<dynamic> list = json.decode(listStr);
        for (var item in list) {
          final n = item['number'] as int?;
          final name = item['name'] as String?;
          if (n != null && name != null) surahNames[n] = name;
        }
      } catch (_) {}

      for (var qariDir in murottalDir.listSync()) {
        if (qariDir is Directory) {
          final qariId = qariDir.path.split(Platform.pathSeparator).last;
          final qariInfo = availableQaris.firstWhere(
            (q) => q.id == qariId,
            orElse: () => QariInfo(
              id: qariId,
              name: qariId,
              country: '',
              folder: '',
              avatar: '',
            ),
          );

          for (var surahDir in qariDir.listSync()) {
            if (surahDir is Directory) {
              final name = surahDir.path.split(Platform.pathSeparator).last;
              final sNum = int.tryParse(name);
              if (sNum != null) {
                int fileCount = 0;
                int totalSize = 0;
                for (var file in surahDir.listSync()) {
                  if (file is File) {
                    fileCount++;
                    totalSize += await file.length();
                  }
                }
                if (fileCount > 0) {
                  result.add({
                    'surahNumber': sNum,
                    'surahName': surahNames[sNum] ?? 'Surah $sNum',
                    'qariId': qariId,
                    'qariName': qariInfo.name,
                    'qariCountry': qariInfo.country,
                    'fileCount': fileCount,
                    'totalSize': totalSize,
                    'path': surahDir.path,
                  });
                }
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[Murottal] Get all downloads error: $e');
    }

    // Sort by surah number
    result.sort((a, b) => (a['surahNumber'] as int).compareTo(b['surahNumber'] as int));
    return result;
  }

  /// Check if a specific surah is downloaded for a specific qari
  Future<bool> isSurahDownloaded(int surahNumber, {String? qariId}) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final targetQariId = qariId ?? _selectedQari.id;
      final sStr = surahNumber.toString().padLeft(3, '0');
      final targetDir = Directory('${dir.path}/murottal/$targetQariId/$sStr');
      if (await targetDir.exists()) {
        final files = targetDir.listSync().whereType<File>().toList();
        return files.isNotEmpty;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Delete downloaded surah for specific qari
  Future<void> deleteDownloadedSurahForQari(int surahNumber, String qariId) async {
    await deleteDownloadedSurah(surahNumber, qariId);
  }

  /// Check internet connectivity
  Future<bool> isOnline() async {
    try {
      final connectivity = Connectivity();
      final result = await connectivity.checkConnectivity();
      if (result.isEmpty) return false;
      return result.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true; // Assume online if check fails
    }
  }

  /// Stream of connectivity changes
  Stream<List<ConnectivityResult>> get connectivityStream => Connectivity().onConnectivityChanged;

  void setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimerMinutes = minutes;
    if (minutes != null && minutes > 0) {
      _sleepTimer = Timer(Duration(minutes: minutes), () async {
        final player = await _getPlayer();
        await player.pause();
        _sleepTimerMinutes = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _playerStateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _indexSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}


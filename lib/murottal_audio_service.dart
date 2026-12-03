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
import 'package:shared_preferences/shared_preferences.dart';
import 'utils/quran_text_helper.dart';
import 'widget_service.dart';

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
    _loadSavedQari();
    _checkDownloadedSurahs();
    _ensureSurahNamesLoaded();
  }

  static const String _prefsSelectedQariKey = 'selected_murottal_qari_id';

  Future<void> _loadSavedQari() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString(_prefsSelectedQariKey);
      if (savedId != null && savedId.isNotEmpty) {
        final match = availableQaris.where((q) => q.id == savedId);
        if (match.isNotEmpty && _selectedQari.id != match.first.id) {
          _selectedQari = match.first;
          _checkDownloadedSurahs();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[Murottal] loadSavedQari error: $e');
    }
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
    return getIndonesianSurahName(
      number,
      _cachedSurahNames[number] ?? 'Surah $number',
    );
  }

  AudioPlayer? _player;
  bool _bgAudioInitialized = false;
  bool _isInitializing = false;
  Future<void>? _initFuture;
  bool _isAutoAdvancing = false;
  String? lastError;

  bool get isInitializing => _isInitializing;
  bool get isAudioInitialized => _bgAudioInitialized;

  /// Lazy & safe initialization untuk JustAudioBackground (mencegah
  /// LateInitializationError: Field '_audioHandler' has not been initialized
  /// ketika startup non-blocking atau saat user menekan play lebih cepat).
  Future<void> ensureInitialized() async {
    if (_bgAudioInitialized) return;
    if (_initFuture != null) {
      await _initFuture;
      return;
    }

    _isInitializing = true;
    final completer = Completer<void>();
    _initFuture = completer.future;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedVol = prefs.getDouble(_prefsVolumeKey);
      if (savedVol != null) {
        _volume = savedVol.clamp(0.0, 1.0);
      }
    } catch (_) {}

    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.kita462.quran.audio',
        androidNotificationChannelName: "Murottal Al-Qur'an",
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidNotificationIcon: 'drawable/ic_notif_saka',
        notificationColor: const Color(0xFF8FA38A),
      );
      _bgAudioInitialized = true;
      completer.complete();
    } catch (e, st) {
      final msg = e.toString();
      // Jika sudah pernah diinisialisasi sebelumnya, tandai sebagai siap
      if (msg.contains('already') || msg.contains('once')) {
        _bgAudioInitialized = true;
      } else {
        debugPrint('[Murottal] JustAudioBackground.init error: $e\n$st');
        _initFuture = null;
      }
      completer.complete();
    } finally {
      _isInitializing = false;
    }
  }

  // Available Qaris
  static const List<QariInfo> availableQaris = [
    QariInfo(id: 'alafasy', name: 'Mishary Rashid Alafasy', country: 'Kuwait', folder: 'Alafasy_128kbps', avatar: 'assets/images/qari/alafasy.jpg'),
    QariInfo(id: 'sudais', name: 'Abdurrahman As-Sudais', country: 'Makkah', folder: 'Abdurrahmaan_As-Sudais_192kbps', avatar: 'assets/images/qari/sudais.jpg'),
    QariInfo(id: 'ghamadi', name: 'Saad Al-Ghamdi', country: 'Madinah', folder: 'Ghamadi_40kbps', avatar: 'assets/images/qari/ghamadi.jpg'),
    QariInfo(id: 'husary', name: 'Mahmoud Khalil Al-Husary', country: 'Mesir', folder: 'Husary_128kbps', avatar: 'assets/images/qari/husary.jpg'),
    QariInfo(id: 'shatri', name: 'Abu Bakr Al-Shatri', country: 'Jeddah', folder: 'Abu_Bakr_Ash-Shaatree_128kbps', avatar: 'assets/images/qari/shatri.jpg'),
    QariInfo(id: 'muaiqly', name: 'Maher Al-Muaiqly', country: 'Makkah', folder: 'MaherAlMuaiqly128kbps', avatar: 'assets/images/qari/muaiqly.jpg'),
  ];

  QariInfo _selectedQari = availableQaris[0];
  QariInfo get selectedQari => _selectedQari;

  /// Mencatat ID Qari yang audio source-nya sedang aktif dimuat di AudioPlayer.
  String? _activePlayingQariId;
  String? get activePlayingQariId => _activePlayingQariId;

  /// Token inkremental & kunci serialisasi agar dua pemanggilan setAudioSource
  /// tidak pernah bertabrakan secara paralel pada ExoPlayer native.
  int _playRequestId = 0;
  Future<void> _audioOpChain = Future<void>.value();

  Future<T> _runSerializedAudioOp<T>(Future<T> Function() op) {
    final completer = Completer<T>();
    _audioOpChain = _audioOpChain.catchError((_) {}).then((_) async {
      try {
        final result = await op();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Notifier frekuensi tinggi untuk posisi & durasi audio — terisolasi dari
  /// `notifyListeners()` agar daftar surah dan layar penuh tidak ikut ter-rebuild setiap tick.
  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<Duration> durationNotifier =
      ValueNotifier<Duration>(Duration.zero);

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

  static const String _prefsVolumeKey = 'murottal_volume';
  double _volume = 1.0;
  double get volume => _volume;

  Future<void> _safeSetVolume(AudioPlayer? player, double vol) async {
    if (player == null) return;
    try {
      await player.setVolume(vol.clamp(0.0, 1.0));
    } catch (e) {
      debugPrint('[Murottal] setVolume ignored error: $e');
    }
  }

  void _safeStartPlay(AudioPlayer player) {
    unawaited(
      player.play().catchError((Object e, StackTrace st) {
        if (e is PlayerInterruptedException) {
          debugPrint('[Murottal] Playback interrupted safely: $e');
          return;
        }
        lastError = e is PlayerException
            ? 'Gagal memutar audio (${e.message ?? 'periksa koneksi'})'
            : 'Gagal memutar audio. Periksa koneksi internet Anda.';
        _isPlaying = false;
        _isBuffering = false;
        debugPrint('[Murottal] Safe play error: $e');
        notifyListeners();
      }),
    );
  }

  Future<void> setVolume(double value) async {
    final clamped = value.clamp(0.0, 1.0);
    _volume = clamped;
    await _safeSetVolume(_player, clamped);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefsVolumeKey, clamped);
    } catch (_) {}
    notifyListeners();
  }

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
    await ensureInitialized();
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
      // Hentikan indikator loading segera saat audio sudah ready/playing/idle/completed
      _isBuffering = !state.playing &&
          (state.processingState == ProcessingState.buffering ||
              state.processingState == ProcessingState.loading);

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
        _isBuffering = false;
        _isPlaying = false;
        debugPrint('[Murottal] $lastError');
        notifyListeners();
      },
    );

    // Listen to current index (for verse tracking)
    _indexSub = _player!.currentIndexStream.listen((index) {
      if (index != null && index >= 0) {
        _currentAyahNumber = index + 1;
        unawaited(_safeSetVolume(_player, _volume));
        if (_currentSurahNumber > 0) {
          unawaited(_persistLastAudioSnapshot(
            surahNumber: _currentSurahNumber,
            surahName: _currentSurahName,
            ayahNumber: _currentAyahNumber,
            qari: _selectedQari,
          ));
        }
        notifyListeners();
      }
    });

    // Listen to position (terisolasi ke positionNotifier)
    _positionSub = _player!.positionStream.listen((pos) {
      _position = pos;
      positionNotifier.value = pos;
    });

    // Listen to duration (terisolasi ke durationNotifier)
    _durationSub = _player!.durationStream.listen((dur) {
      _duration = dur ?? Duration.zero;
      durationNotifier.value = _duration;
    });

    return _player!;
  }

  /// Membersihkan sisa file cache streaming audio sementara di `getTemporaryDirectory()`
  /// saat aplikasi dibuka agar penyimpanan HP tidak membengkak.
  Future<void> cleanupTemporaryAudioCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      if (!await tempDir.exists()) return;

      await for (final entity in tempDir.list(followLinks: false)) {
        final name = entity.path.toLowerCase();
        final isAudioTemp = name.endsWith('.mp3') ||
            name.endsWith('.tmp') ||
            name.endsWith('.exo') ||
            name.contains('just_audio') ||
            name.contains('exo_cache') ||
            name.contains('audio_cache');
        if (isAudioTemp) {
          try {
            await entity.delete(recursive: true);
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('[Murottal] cleanupTemporaryAudioCache skipped: $e');
    }
  }

  /// Mengganti Qari aktif, menyimpan ke SharedPreferences, dan langsung
  /// memuat ulang source audio jika ada surah yang sedang aktif (playing/paused).
  Future<void> setQari(QariInfo qari) async {
    await ensureInitialized();
    final isQariChanged = _selectedQari.id != qari.id;
    final needsPlayerReload =
        _currentSurahNumber > 0 && _activePlayingQariId != qari.id;

    if (!isQariChanged && !needsPlayerReload) return;

    _selectedQari = qari;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsSelectedQariKey, qari.id);
    } catch (e) {
      debugPrint('[Murottal] Save qari pref error: $e');
    }

    unawaited(_checkDownloadedSurahs());
    notifyListeners();

    if (_currentSurahNumber > 0 && _activePlayingQariId != qari.id) {
      final wasPlaying = _isPlaying;
      final targetSurah = _currentSurahNumber;
      final targetSurahName = _currentSurahName;
      final targetAyah = _currentAyahNumber;

      // Hentikan & bersihkan audio source Qari lama segera
      try {
        if (_player != null) {
          await _player!.stop();
        }
      } catch (e) {
        debugPrint('[Murottal] Stop old qari error: $e');
      }
      _activePlayingQariId = null;
      _position = Duration.zero;
      notifyListeners();

      // Muat ulang surah yang sama dengan URL milik Qari baru dari Duration.zero
      await playSurah(
        surahNumber: targetSurah,
        surahName: targetSurahName,
        initialAyah: targetAyah,
        autoPlay: wasPlaying,
      );
    }
  }

  /// Alias untuk [setQari] agar pemanggilan changeQari tetap kompatibel.
  Future<void> changeQari(QariInfo qari) => setQari(qari);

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
    // Format nama file menyertakan ID Qari agar file offline antar-Qari tidak pernah tertukar
    final taggedFile = File(
      '${dir.path}/murottal/${targetQari.id}/$sStr/${targetQari.id}_$sStr$aStr.mp3',
    );
    if (await taggedFile.exists()) return taggedFile;
    // Fallback kompatibilitas file unduhan lama di dalam folder Qari
    final legacyFile =
        File('${dir.path}/murottal/${targetQari.id}/$sStr/$sStr$aStr.mp3');
    if (await legacyFile.exists()) return legacyFile;
    return taggedFile;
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
      _currentSurahName = getIndonesianSurahName(
        surahNumber,
        surahData['name_latin']?.toString() ?? 'Surah $surahNumber',
      );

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

  final Map<String, Uri> _cachedQariArtUris = {};

  /// Menyalin aset foto Qori terpilih ke file temporary agar dapat dibaca
  /// langsung oleh sistem notifikasi Android/iOS sebagai `artUri` pada MediaItem.
  Future<Uri?> _getArtUriForQari(QariInfo qari) async {
    final cached = _cachedQariArtUris[qari.id];
    if (cached != null) {
      if (cached.scheme != 'file' || await File(cached.toFilePath()).exists()) {
        return cached;
      }
    }

    try {
      final avatar = qari.avatar.trim();
      if (avatar.startsWith('http://') || avatar.startsWith('https://')) {
        final uri = Uri.parse(avatar);
        _cachedQariArtUris[qari.id] = uri;
        return uri;
      }

      if (avatar.isNotEmpty) {
        final tempDir = await getTemporaryDirectory();
        final ext = avatar.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        final outFile = File('${tempDir.path}/qari_art_${qari.id}.$ext');
        if (!await outFile.exists() || (await outFile.length()) == 0) {
          final byteData = await rootBundle.load(avatar);
          await outFile.writeAsBytes(
            byteData.buffer.asUint8List(
              byteData.offsetInBytes,
              byteData.lengthInBytes,
            ),
            flush: true,
          );
        }
        final uri = Uri.file(outFile.path);
        _cachedQariArtUris[qari.id] = uri;
        return uri;
      }
    } catch (e) {
      debugPrint('[Murottal] _getArtUriForQari(${qari.id}) error: $e');
    }
    return null;
  }

  /// Main play method with offline & local file prioritization
  Future<void> playSurah({
    required int surahNumber,
    required String surahName,
    int initialAyah = 1,
    bool autoPlay = true,
  }) async {
    await ensureInitialized();
    final targetQari = _selectedQari;

    // Hanya lewati muat ulang jika surah DAN Qari yang dimuat di player benar-benar sama
    if (surahNumber == _currentSurahNumber &&
        _activePlayingQariId == targetQari.id &&
        _player?.audioSource != null &&
        initialAyah == _currentAyahNumber) {
      if (autoPlay && !_player!.playing) {
        await _safeSetVolume(_player, _volume);
        _safeStartPlay(_player!);
      }
      return;
    }

    final int requestId = ++_playRequestId;
    lastError = null;
    _currentSurahNumber = surahNumber;
    _currentSurahName = surahName;
    _currentAyahNumber = initialAyah;
    _position = Duration.zero;
    _isBuffering = true;
    notifyListeners();

    debugPrint('[Murottal] playSurah: #$surahNumber ($surahName) ayah=$initialAyah qari=${targetQari.id} (${targetQari.folder})');

    await _loadSurahData(surahNumber);
    if (requestId != _playRequestId) return;

    if (_totalAyahs <= 0) {
      lastError = 'Data surat tidak ditemukan (0 ayat)';
      _isBuffering = false;
      notifyListeners();
      return;
    }

    final online = await isOnline();
    if (requestId != _playRequestId) return;

    try {
      final player = await _getPlayer();
      if (requestId != _playRequestId) return;

      final qariArtUri = await _getArtUriForQari(targetQari);
      if (requestId != _playRequestId) return;

      // Build audio sources — tagged with MediaItem (menyertakan Qari ID)
      final audioSources = <AudioSource>[];
      bool allFilesLocal = true;

      for (int i = 1; i <= _totalAyahs; i++) {
        final mediaItem = MediaItem(
          id: '${targetQari.id}_${surahNumber}_$i',
          album: 'Surat $surahName',
          title: '$surahName • Ayat $i',
          artist: targetQari.name,
          artUri: qariArtUri,
        );

        bool usedLocal = false;
        try {
          final localFile = await _getLocalAyahFile(surahNumber, i, targetQari);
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
          final url = getAyahAudioUrl(surahNumber, i, targetQari);
          audioSources.add(AudioSource.uri(Uri.parse(url), tag: mediaItem));
        }
      }

      if (requestId != _playRequestId) return;

      debugPrint('[Murottal] Built ${audioSources.length} audio sources for ${targetQari.id} (All local: $allFilesLocal)');

      final playlist = ConcatenatingAudioSource(
        useLazyPreparation: true,
        children: audioSources,
      );

      // Stop & muat source audio secara serial agar tidak ada setAudioSource paralel
      await _runSerializedAudioOp(() async {
        if (requestId != _playRequestId) return;
        await player.stop();
        if (requestId != _playRequestId) return;

        final initialIdx = (initialAyah - 1).clamp(0, audioSources.length - 1);
        await player.setAudioSource(
          playlist,
          initialIndex: initialIdx,
          initialPosition: Duration.zero,
        );
      });
      if (requestId != _playRequestId) return;

      _activePlayingQariId = targetQari.id;

      // Set speed, volume, and loop mode (hanya setelah setAudioSource berhasil)
      try {
        await player.setSpeed(_playbackSpeed);
      } catch (_) {}
      await _safeSetVolume(player, _volume);
      try {
        await player.setLoopMode(_justAudioLoopMode);
      } catch (_) {}
      if (requestId != _playRequestId) return;

      // Start playback jika autoPlay aktif
      if (autoPlay) {
        _safeStartPlay(player);
      }
      _isBuffering = false;
      notifyListeners();

      // Simpan state audio terakhir untuk pemutaran latar belakang dari Home Widget
      unawaited(_persistLastAudioSnapshot(
        surahNumber: surahNumber,
        surahName: _currentSurahName,
        ayahNumber: initialAyah,
        qari: targetQari,
      ));
      debugPrint('[Murottal] Source ready (autoPlay=$autoPlay, qari=${targetQari.id})');

    } on PlayerException catch (e) {
      if (requestId != _playRequestId) return;
      lastError = 'Gagal memuat audio (${e.message ?? 'periksa koneksi'})';
      debugPrint('[Murottal] PlayerException in playSurah: $e');
      _isBuffering = false;
      _isPlaying = false;
      notifyListeners();
    } on PlayerInterruptedException catch (e) {
      debugPrint('[Murottal] PlayerInterruptedException in playSurah: $e');
    } on PlatformException catch (e) {
      if (requestId != _playRequestId) return;
      lastError = 'Pemutar audio sedang sibuk (${e.message ?? e.code}). Coba lagi.';
      debugPrint('[Murottal] PlatformException in playSurah: $e');
      _isBuffering = false;
      _isPlaying = false;
      notifyListeners();
    } catch (e, st) {
      if (requestId != _playRequestId) return;
      lastError = 'Gagal memutar audio. Periksa koneksi internet Anda.';
      debugPrint('[Murottal] ERROR in playSurah: $e\n$st');
      _isBuffering = false;
      _isPlaying = false;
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
    await ensureInitialized();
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

  Future<void> _persistLastAudioSnapshot({
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    required QariInfo qari,
  }) async {
    try {
      final url = getAyahAudioUrl(surahNumber, ayahNumber, qari);
      String? localPath;
      try {
        final localFile = await _getLocalAyahFile(surahNumber, ayahNumber, qari);
        if (await localFile.exists() && (await localFile.length()) > 500) {
          localPath = localFile.path;
        }
      } catch (_) {}

      await WidgetService.saveLastAudioState(
        surahNumber: surahNumber,
        surahName: surahName,
        ayahNumber: ayahNumber,
        qariId: qari.id,
        qariName: qari.name,
        audioUrl: url,
        localFilePath: localPath,
      );
    } catch (e) {
      debugPrint('[Murottal] persistLastAudioSnapshot error: $e');
    }
  }

  /// Toggle Play/Pause langsung dari Home Screen Widget (background/headless).
  /// Memprioritaskan file lokal offline jika ada, atau streaming langsung dari
  /// `last_audio_url` tanpa memuat ulang daftar surah JSON agar instan.
  Future<bool> togglePlayPauseFromWidget() async {
    try {
      await ensureInitialized();
      final player = await _getPlayer();

      if (player.playing) {
        await player.pause();
        _isPlaying = false;
        notifyListeners();
        return false;
      }

      if (player.audioSource != null && _currentSurahNumber > 0) {
        unawaited(player.play());
        _isPlaying = true;
        notifyListeners();
        return true;
      }

      // Cold/idle start dari Home Widget: ambil state terakhir dari penyimpanan lokal
      final last = await WidgetService.getLastAudioState();
      final surahNumber = (last['surahNumber'] as int?) ?? 1;
      final surahName = (last['surahName'] as String?)?.isNotEmpty == true
          ? last['surahName'] as String
          : 'Al-Fatihah';
      final ayahNumber = (last['ayahNumber'] as int?) ?? 1;
      final qariId = (last['qariId'] as String?) ?? _selectedQari.id;
      final savedUrl = (last['audioUrl'] as String?) ?? '';
      final savedLocalPath = (last['localFilePath'] as String?) ?? '';

      final qariMatch = availableQaris.where((q) => q.id == qariId);
      final targetQari = qariMatch.isNotEmpty ? qariMatch.first : _selectedQari;

      _selectedQari = targetQari;
      _currentSurahNumber = surahNumber;
      _currentSurahName = surahName;
      _currentAyahNumber = ayahNumber;
      _activePlayingQariId = targetQari.id;

      final qariArtUri = await _getArtUriForQari(targetQari);
      final mediaItem = MediaItem(
        id: '${targetQari.id}_${surahNumber}_$ayahNumber',
        album: 'Surat $surahName',
        title: '$surahName • Ayat $ayahNumber',
        artist: targetQari.name,
        artUri: qariArtUri,
      );

      AudioSource? source;
      if (savedLocalPath.isNotEmpty) {
        final f = File(savedLocalPath);
        if (await f.exists() && (await f.length()) > 500) {
          source = AudioSource.file(f.path, tag: mediaItem);
        }
      }
      if (source == null) {
        try {
          final localFile =
              await _getLocalAyahFile(surahNumber, ayahNumber, targetQari);
          if (await localFile.exists() && (await localFile.length()) > 500) {
            source = AudioSource.file(localFile.path, tag: mediaItem);
          }
        } catch (_) {}
      }

      if (source == null) {
        final effectiveUrl = savedUrl.isNotEmpty
            ? savedUrl
            : getAyahAudioUrl(surahNumber, ayahNumber, targetQari);
        source = AudioSource.uri(Uri.parse(effectiveUrl), tag: mediaItem);
      }

      await player.setAudioSource(source, initialPosition: Duration.zero);
      try {
        await player.setSpeed(_playbackSpeed);
      } catch (_) {}
      await _safeSetVolume(player, _volume);
      _safeStartPlay(player);
      _isPlaying = true;
      _isBuffering = false;
      notifyListeners();
      return true;
    } catch (e) {
      lastError = 'Widget toggle error: $e';
      debugPrint('[Murottal] $lastError');
      _isPlaying = false;
      _isBuffering = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> togglePlayPause() async {
    await ensureInitialized();
    try {
      final player = await _getPlayer();
      if (player.playing) {
        await player.pause();
      } else {
        if ((player.audioSource == null ||
                _activePlayingQariId != _selectedQari.id) &&
            _currentSurahNumber > 0) {
          await playSurah(
            surahNumber: _currentSurahNumber,
            surahName: _currentSurahName,
            initialAyah: _currentAyahNumber,
          );
        } else {
          await _safeSetVolume(player, _volume);
          _safeStartPlay(player);
        }
      }
    } catch (e) {
      lastError = 'Gagal mengubah status putar. Coba lagi.';
      debugPrint('[Murottal] Toggle error: $e');
      _isPlaying = false;
      _isBuffering = false;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    try {
      _playRequestId++;
      _isPlaying = false;
      _isBuffering = false;
      _activePlayingQariId = null;
      _currentSurahNumber = 0;
      _currentSurahName = '';
      _currentAyahNumber = 1;
      _totalAyahs = 0;
      _position = Duration.zero;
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
    await ensureInitialized();
    final player = await _getPlayer();
    if (player.hasNext) {
      await player.seekToNext();
    } else {
      // Last ayah in surah reached -> play next surah
      await playNextSurah();
    }
  }

  Future<void> previousAyah() async {
    await ensureInitialized();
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
    await ensureInitialized();
    final player = await _getPlayer();
    await player.seek(pos);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    await ensureInitialized();
    _playbackSpeed = speed;
    final player = await _getPlayer();
    await player.setSpeed(speed);
    notifyListeners();
  }

  Future<void> setLoopMode(MurottalLoopMode mode) async {
    await ensureInitialized();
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
          final file = File('${targetDir.path}/${targetQari.id}_$sStr$aStr.mp3');
          final legacyFile = File('${targetDir.path}/$sStr$aStr.mp3');

          if ((await file.exists() && (await file.length()) > 500) ||
              (await legacyFile.exists() && (await legacyFile.length()) > 500)) {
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
                    'surahName': getIndonesianSurahName(
                      sNum,
                      surahNames[sNum] ?? 'Surah $sNum',
                    ),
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


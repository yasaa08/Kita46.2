import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_settings.dart';
import 'main.dart';
import 'widget_service.dart';
import 'streak_service.dart';

class Pr13DetailPage extends StatefulWidget {
  final Map<String, dynamic> doaData;
  final int? initialCount;

  const Pr13DetailPage({super.key, required this.doaData, this.initialCount});

  @override
  State<Pr13DetailPage> createState() => _Pr13DetailPageState();
}

class _Pr13DetailPageState extends State<Pr13DetailPage>
    with TickerProviderStateMixin {
  int _counter = 0;
  bool _isCompleted = false;
  bool _showCompletionAnim = false;

  String _pr9Session = 'pagi';
  late int _maxCount;

  int get _prId => widget.doaData['id'] ?? 0;
  bool get _isPr9 => _prId == 9;
  bool get _isPr12 => _prId == 12;
  bool get _isPr13 => _prId == 13;

  late AnimationController _checkAnimCtrl;
  late Animation<double> _checkAnim;

  late AnimationController _counterPulseCtrl;
  Timer? _saveTimer;

  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChange);
    _counter = widget.initialCount ?? 0;
    _maxCount = _isPr9 ? 3 : (_isPr12 ? 400 : 100);

    _checkAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _checkAnim = CurvedAnimation(parent: _checkAnimCtrl, curve: Curves.elasticOut);

    _counterPulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  void _onSettingsChange() => setState(() {});

  Future<void> _initialize() async {
    if (_isPr9) _determineSession();
    await _checkDailyReset();
    if (_isPr9) await _checkPr9SessionReset();
  }

  String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _checkDailyReset() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;

    final title = widget.doaData['title'] ?? '';
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('pr13_progress')
          .doc(title)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        final lastResetDate = data['lastResetDate'] as String?;
        final today = _todayStr();

        if (lastResetDate != today) {
          _counter = 0;
          _isCompleted = false;
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('pr13_progress')
              .doc(title)
              .set({
            'count': 0,
            'lastResetDate': today,
            'completedToday': false,
            'lastUpdated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } else {
          _isCompleted = data['completedToday'] == true;
          _counter = (data['count'] as int?) ?? _counter;
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _determineSession() {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 11) {
      _pr9Session = 'pagi';
      _maxCount = 3;
    } else if (hour >= 11 && hour < 19) {
      _pr9Session = 'sore';
      _maxCount = 3;
    } else {
      _pr9Session = 'malam';
      _maxCount = 999999;
    }
  }

  Future<void> _checkPr9SessionReset() async {
    _determineSession();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      if (mounted) setState(() {});
      return;
    }

    final title = widget.doaData['title'] ?? '';
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('pr13_progress')
          .doc(title)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        final lastSession = data['sessionType'] as String?;
        final lastSessionDate = data['sessionDate'] as String?;
        final today = _todayStr();

        if (lastSession != _pr9Session || lastSessionDate != today) {
          _counter = 0;
          _isCompleted = false;
          await _savePr9Session();
        } else {
          _counter = (data['count'] as int?) ?? 0;
        }
      } else {
        _counter = 0;
        await _savePr9Session();
      }
      if (mounted) setState(() {});
    } catch (_) {
      _counter = 0;
      if (mounted) setState(() {});
    }
  }

  Future<void> _savePr9Session() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('pr13_progress')
        .doc(widget.doaData['title'] ?? '')
        .set({
      'sessionType': _pr9Session,
      'sessionDate': _todayStr(),
      'count': _counter,
      'completedToday': false,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _debouncedSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1500), () {
      _autoSaveCounter();
    });
  }

  void _incrementCounter() {
    if (_isCompleted) return;
    if (_counter >= _maxCount) return;

    if (AppSettings().hapticEnabled) HapticFeedback.mediumImpact();
    setState(() {
      _counter++;
    });
    _counterPulseCtrl.forward(from: 0.0);

    _debouncedSave();

    if (_counter >= _maxCount && _maxCount < 999999) {
      _onReachMax();
    }
  }

  void _onReachMax() {
    if (AppSettings().hapticEnabled) {
      HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 200), () {
        HapticFeedback.heavyImpact();
      });
    }
    setState(() {
      _isCompleted = true;
      _showCompletionAnim = _isPr9;
    });

    if (_isPr9) {
      _checkAnimCtrl.forward(from: 0.0);
    }

    _saveTimer?.cancel();
    if (!_isPr9) {
      _saveCompletion();
    }
    StreakService().recordActivity('pr13');

    if (_isPr9) {
      showTopNotification(
        context,
        'Selesai sesi $_pr9Session!',
        bgColor: sageColor,
      );

      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Navigator.pop(context, true);
      });
    }
  }

  Future<void> _saveCompletion() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;

    final title = widget.doaData['title'] ?? '';
    final today = _todayStr();
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('pr13_progress')
        .doc(title)
        .set({
      'count': _counter,
      'completedToday': true,
      'lastResetDate': today,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'last_pr13_title': title,
      'last_pr13_count': _counter,
      'last_pr13_date': today,
    }, SetOptions(merge: true));

    WidgetService.updateWidget(
      prTitle: title,
      prCount: _counter.toString(),
      prDate: today,
    );
  }

  Future<void> _autoSaveCounter() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    try {
      final title = widget.doaData['title'] ?? '';
      final today = _todayStr();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('pr13_progress')
          .doc(title)
          .set({
        'count': _counter,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!_isPr9) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'last_pr13_title': title,
          'last_pr13_count': _counter,
          'last_pr13_date': today,
        }, SetOptions(merge: true));

        WidgetService.updateWidget(
          prTitle: title,
          prCount: _counter.toString(),
          prDate: today,
        );
      }
    } catch (_) {}
  }

  void _resetCounter() {
    if (_isPr9) {
      _determineSession();
    }
    setState(() {
      _counter = 0;
      _isCompleted = false;
      _showCompletionAnim = false;
    });
    
    _saveTimer?.cancel();
    
    if (_isPr9) {
      _savePr9Session();
    } else {
      _autoSaveCounter();
    }
    showTopNotification(context, 'Hitungan direset!');
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChange);
    _saveTimer?.cancel();
    _autoSaveCounter();
    _counterPulseCtrl.dispose();
    _checkAnimCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final bg = bgColor;
    final surface = surfaceColor;
    final text = textColor;

    final String title = widget.doaData['title'] ?? '';
    final String arabic = widget.doaData['arabic'] ?? '';
    final String latin = widget.doaData['latin'] ?? '';
    final String translation = widget.doaData['translation'] ?? '';
    final String notes = widget.doaData['notes'] ?? '';

    final onSageTextColor = settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _saveTimer?.cancel();
          _autoSaveCounter();
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w500, fontSize: 18, color: text)),
          backgroundColor: bg,
          foregroundColor: text,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(Icons.refresh_rounded, color: text.withOpacity(0.5)),
              tooltip: 'Reset',
              onPressed: () {
                if (settings.hapticEnabled) HapticFeedback.lightImpact();
                _resetCounter();
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (arabic.isNotEmpty)
                    Text(
                      arabic,
                      textAlign: TextAlign.right,
                      style: settings.getArabicStyle(
                          fontSize: settings.arabicFontSize + 4,
                          color: sageColor,
                          height: 1.9),
                    ).animate().fadeIn(duration: 400.ms),
                  const SizedBox(height: 24),
                  if (latin.isNotEmpty)
                    Text(
                      latin,
                      style: TextStyle(
                          fontSize: 16,
                          color: text,
                          fontWeight: FontWeight.w500),
                    ).animate().fadeIn(delay: 100.ms, duration: 400.ms),
                  const SizedBox(height: 12),
                  if (translation.isNotEmpty)
                    Text(
                      translation,
                      style: TextStyle(
                          color: text.withOpacity(0.65),
                          fontSize: 15,
                          height: 1.5),
                    ).animate().fadeIn(delay: 200.ms, duration: 400.ms),
                  const SizedBox(height: 32),
                  if (notes.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(20.0),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: text.withOpacity(0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(Icons.info_outline_rounded,
                                color: sageColor, size: 20),
                            const SizedBox(width: 8),
                            Text('Keterangan:',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: sageColor,
                                    fontSize: 14)),
                          ]),
                          const SizedBox(height: 12),
                          Text(notes,
                              style: TextStyle(
                                  color: text.withOpacity(0.7),
                                  fontSize: 14,
                                  height: 1.5)),
                        ],
                      ),
                    ).animate().fadeIn(delay: 300.ms),
                ],
              ),
            ),
          ),

          Container(
            padding:
                const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 40),
            decoration: BoxDecoration(
              color: _isCompleted ? sageColor.withOpacity(0.15) : surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(40)),
              boxShadow: [
                BoxShadow(
                  color: (settings.isDarkMode ? Colors.black : Colors.black26).withOpacity(0.15),
                  blurRadius: 20,
                  offset: const Offset(0, -5),
                )
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isPr9 && _pr9Session == 'malam')
                  Text(
                    "Malam: unlimited",
                    style: TextStyle(color: text.withOpacity(0.4), fontSize: 12),
                  )
                else if (_isPr9)
                  Text(
                    "Sesi $_pr9Session: sisa ${_maxCount - _counter}x",
                    style: TextStyle(color: text.withOpacity(0.4), fontSize: 12),
                  )
                else if (_isCompleted)
                  Text(
                    "Target $_maxCount dzikir hari ini selesai",
                    style: TextStyle(
                      color: sageColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    "Tap untuk menghitung • Target: $_maxCount",
                    style: TextStyle(color: text.withOpacity(0.45), fontSize: 12),
                  ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: (!_isPr9 && _isCompleted)
                        ? [
                            BoxShadow(
                              color: sageColor.withOpacity(0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Material(
                    color: _isPr9
                        ? (_isCompleted
                            ? sageColor
                            : _maxCount < 999999 && _counter > 0
                                ? sageColor.withOpacity(0.3)
                                : sageColor)
                        : (_isCompleted
                            ? sageColor
                            : (settings.isDarkMode
                                ? surfaceColor.withOpacity(0.8)
                                : const Color(0xFFF1F4F1))),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(40),
                      side: BorderSide(
                        color: _isPr9
                            ? Colors.transparent
                            : (_isCompleted
                                ? sageColor
                                : sageColor.withOpacity(0.3)),
                        width: _isCompleted ? 2 : 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _isCompleted ? null : _incrementCounter,
                      child: Container(
                        width: double.infinity,
                        height: 140,
                        alignment: Alignment.center,
                        child: _isPr9 && _showCompletionAnim && _isCompleted
                            ? ScaleTransition(
                                scale: _checkAnim,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.check_circle_rounded,
                                        size: 48, color: onSageTextColor),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Selesai $_pr9Session!',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: onSageTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ScaleTransition(
                                    scale: Tween<double>(begin: 1.0, end: 1.08)
                                        .animate(
                                      CurvedAnimation(
                                        parent: _counterPulseCtrl,
                                        curve: Curves.easeOut,
                                      ),
                                    ),
                                    child: Text(
                                      '$_counter',
                                      style: TextStyle(
                                        fontSize: 64,
                                        fontWeight: FontWeight.bold,
                                        color: _isPr9
                                            ? onSageTextColor
                                            : (_isCompleted
                                                ? onSageTextColor
                                                : sageColor),
                                      ),
                                    ),
                                  ),
                                  if (_isPr9)
                                    if (_pr9Session == 'malam')
                                      const SizedBox.shrink()
                                    else
                                      Text(
                                        '/ $_maxCount',
                                        style: TextStyle(
                                          fontSize: 16,
                                          color:
                                              onSageTextColor.withOpacity(0.7),
                                        ),
                                      )
                                  else
                                    Text(
                                      _isCompleted
                                          ? '/ $_maxCount • Selesai'
                                          : '/ $_maxCount',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: _isCompleted
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: _isCompleted
                                            ? onSageTextColor.withOpacity(0.85)
                                            : text.withOpacity(0.45),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ).animate(key: ValueKey(_counter)).scale(
                  begin: const Offset(0.96, 0.96),
                  end: const Offset(1.0, 1.0),
                  duration: 150.ms,
                  curve: Curves.easeOut,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
}

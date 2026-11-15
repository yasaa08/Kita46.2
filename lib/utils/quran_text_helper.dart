import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_settings.dart';

// ══════════════════════════════════════════════════════════════════════════════
// 1. TRANSLITERASI ARAB KE LATIN INDONESIA STANDAR (KEMENAG)
// ══════════════════════════════════════════════════════════════════════════════

class QuranTransliterator {
  static const Map<String, String> _consonants = {
    'ا': '',
    'أ': 'a',
    'إ': 'i',
    'آ': 'ā',
    'ء': "'",
    'ئ': "'",
    'ؤ': "'",
    'ب': 'b',
    'ت': 't',
    'ث': 'ts',
    'ج': 'j',
    'ح': 'ḥ',
    'خ': 'kh',
    'د': 'd',
    'ذ': 'dz',
    'ر': 'r',
    'ز': 'z',
    'س': 's',
    'ش': 'sy',
    'ص': 'ṣ',
    'ض': 'ḍ',
    'ط': 'ṭ',
    'ظ': 'ẓ',
    'ع': "'",
    'غ': 'gh',
    'ف': 'f',
    'ق': 'q',
    'ك': 'k',
    'ل': 'l',
    'م': 'm',
    'ن': 'n',
    'ه': 'h',
    'ة': 'h',
    'و': 'w',
    'ي': 'y',
    'ى': 'ā',
  };

  /// Mengonversi ayat Al-Qur'an berharakat menjadi transliterasi Latin yang rapi
  static String toLatin(String arabic) {
    if (arabic.trim().isEmpty) return '';

    // Bersihkan tanda waqaf & nomor ayat dekoratif
    final clean = arabic
        .replaceAll(
            RegExp(r'[\u06D6-\u06ED\u0615-\u061A\uFD3E\uFD3F0-9\u0660-\u0669]'),
            '')
        .trim();

    final buffer = StringBuffer();
    final runes = clean.runes.toList();
    final length = runes.length;

    for (int i = 0; i < length; i++) {
      final ch = String.fromCharCode(runes[i]);

      if (ch == ' ') {
        buffer.write(' ');
        continue;
      }

      // Deteksi Lafadz Allah
      if (ch == 'ل' && i + 4 < length) {
        final slice = clean.substring(i, (i + 6).clamp(0, length));
        if (slice.startsWith('للّٰهِ') || slice.startsWith('لَّهِ')) {
          buffer.write('llāhi');
          i += 4;
          continue;
        }
      }

      bool hasTasydid = false;
      String? vowel;
      bool hasMad = false;

      int j = i + 1;
      while (j < length) {
        final mark = runes[j];
        if (mark == 0x0651) {
          hasTasydid = true;
        } else if (mark == 0x064E) {
          vowel = 'a';
        } else if (mark == 0x0650) {
          vowel = 'i';
        } else if (mark == 0x064F) {
          vowel = 'u';
        } else if (mark == 0x064B) {
          vowel = 'an';
        } else if (mark == 0x064D) {
          vowel = 'in';
        } else if (mark == 0x064C) {
          vowel = 'un';
        } else if (mark == 0x0652 || mark == 0x06E1) {
          vowel = '';
        } else if (mark == 0x0670) {
          vowel = 'ā';
          hasMad = true;
        } else if (mark == 0x0653 || mark == 0x06E4) {
          hasMad = true;
        } else {
          break;
        }
        j++;
      }

      String latinConsonant = _consonants[ch] ?? ch;

      if (hasTasydid && latinConsonant.isNotEmpty) {
        latinConsonant = '$latinConsonant$latinConsonant';
      }

      if (j < length && !hasMad && vowel != null) {
        final nextChar = String.fromCharCode(runes[j]);
        if (vowel == 'a' && (nextChar == 'ا' || nextChar == 'ى')) {
          vowel = 'ā';
          j++;
        } else if (vowel == 'i' && nextChar == 'ي') {
          vowel = 'ī';
          j++;
        } else if (vowel == 'u' && nextChar == 'و') {
          vowel = 'ū';
          j++;
        }
      }

      buffer.write(latinConsonant);
      if (vowel != null) {
        buffer.write(vowel);
      }

      i = j - 1;
    }

    String result = buffer.toString();
    result = result.replaceAll(RegExp(r'\s+'), ' ');
    result = result.replaceAll("''", "'");

    return result.trim();
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// 2. KLASIFIKASI & DATA HUKUM TAJWID STANDAR (QURAN.COM & KEMENAG)
// ══════════════════════════════════════════════════════════════════════════════

enum TajweedRule {
  ghunnahMusyaddadah,
  idghamMimi,
  ikhfaSyafawi,
  iqlab,
  idghamBighunnah,
  idghamBilaghunnah,
  ikhfaHaqiqi,
  qalqalahSughra,
  qalqalahKubra,
  madLazim,
  madWajibMuttasil,
  madJaizMunfasil,
  madAridhLissukun,
  alifLamSyamsiyah,
}

class TajweedInfo {
  final TajweedRule rule;
  final String ruleName;
  final String category;
  final String arabicSample;
  final Color color;
  final String harakat;
  final String description;
  final String recitationGuide;

  const TajweedInfo({
    required this.rule,
    required this.ruleName,
    required this.category,
    required this.arabicSample,
    required this.color,
    required this.harakat,
    required this.description,
    required this.recitationGuide,
  });

  static TajweedInfo create(TajweedRule rule, String sample) {
    switch (rule) {
      case TajweedRule.ghunnahMusyaddadah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Ghunnah Musyaddadah",
          category: "Hukum Ghunnah (Dengung)",
          arabicSample: sample,
          color: const Color(0xFF2ECC71), // Emerald Green
          harakat: "2 Harakat",
          description:
              "Terjadi pada huruf Nun bertasydid (نّ) atau Mim bertasydid (مّ). Wajib dibaca dengan dengung yang jelas dan tertahan.",
          recitationGuide:
              "Tahan getaran suara dengung di pangkal hidung (khaisyum) selama 2 harakat sebelum melanjutkan bacaan.",
        );

      case TajweedRule.idghamMimi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Mimi (Mutamatsilain)",
          category: "Hukum Mim Mati",
          arabicSample: sample,
          color: const Color(0xFF00BFA5), // Teal Green
          harakat: "2 Harakat (Dengung)",
          description:
              "Terjadi saat Mim sukun (مْ) bertemu sesama huruf Mim (م/مّ). Suara Mim pertama dimasukkan sepenuhnya ke dalam Mim kedua disertai dengung.",
          recitationGuide:
              "Rapatkan kedua bibir dan dengungkan suara ke rongga hidung selama 2 ketukan harakat.",
        );

      case TajweedRule.ikhfaSyafawi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Ikhfa' Syafawi",
          category: "Hukum Mim Mati",
          arabicSample: sample,
          color: const Color(0xFFFB8C00), // Peach Orange
          harakat: "2 Harakat (Samar Dengung)",
          description:
              "Terjadi saat Mim sukun (مْ) bertemu huruf Ba (ب). Bunyi Mim disamarkan di kedua bibir disertai ghunnah (dengung).",
          recitationGuide:
              "Temukan kedua bibir dengan ringan tanpa ditekan kuat, lalu dengungkan suara selama 2 harakat.",
        );

      case TajweedRule.iqlab:
        return TajweedInfo(
          rule: rule,
          ruleName: "Iqlab",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF00ACC1), // Cyan / Biru Laut
          harakat: "2 Harakat (Dengung)",
          description:
              "Terjadi saat Nun sukun (نْ) atau Tanwin (ً ٍ ٌ) bertemu huruf Ba (ب). Bunyi ditukar menjadi huruf Mim samar disertai dengung.",
          recitationGuide:
              "Ubah lafal 'N' menjadi 'M' samar dengan merapatkan bibir secara rileks dan tahan dengung 2 harakat.",
        );

      case TajweedRule.idghamBighunnah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Bighunnah",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF26A69A), // Mint Green
          harakat: "2 Harakat (Dengung)",
          description:
              "Terjadi saat Nun sukun atau Tanwin bertemu salah satu huruf: Ya (ي), Nun (ن), Mim (م), atau Waw (و) pada kata terpisah.",
          recitationGuide:
              "Leburkan bunyi Nun/Tanwin ke huruf berikutnya sambil mendengungkan suara ke pangkal hidung selama 2 harakat.",
        );

      case TajweedRule.idghamBilaghunnah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Bilaghunnah",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF90A4AE), // Slate Silver (Silent)
          harakat: "Tanpa Dengung",
          description:
              "Terjadi saat Nun sukun atau Tanwin bertemu huruf Lam (ل) atau Ra (ر). Huruf pertama melebur sempurna tanpa dengung.",
          recitationGuide:
              "Langsung masukkan bunyi ke huruf Lam atau Ra dengan tegas dan bersih tanpa menahan dengung.",
        );

      case TajweedRule.ikhfaHaqiqi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Ikhfa' Haqiqi",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFFFF9800), // Amber / Oranye
          harakat: "2 Harakat (Samar)",
          description:
              "Terjadi saat Nun sukun atau Tanwin bertemu salah satu dari 15 huruf Ikhfa (ت ث ج د ذ ز س ش ص ض ط ظ ف ق ك).",
          recitationGuide:
              "Samarkan bunyi 'N' menuju makhraj huruf berikutnya disertai dengung di rongga hidung selama 2 harakat.",
        );

      case TajweedRule.qalqalahSughra:
        return TajweedInfo(
          rule: rule,
          ruleName: "Qalqalah Sughra",
          category: "Qalqalah (Pantulan)",
          arabicSample: sample,
          color: const Color(0xFF03A9F4), // Light Sky Blue
          harakat: "Pantulan Ringan",
          description:
              "Huruf Qalqalah (ق ط ب ج د) berharakat sukun asli di tengah kata atau kalimat.",
          recitationGuide:
              "Pantulkan makhraj huruf dengan getaran ringan dan alami tanpa memutuskan kesinambungan bacaan.",
        );

      case TajweedRule.qalqalahKubra:
        return TajweedInfo(
          rule: rule,
          ruleName: "Qalqalah Kubra",
          category: "Qalqalah (Pantulan)",
          arabicSample: sample,
          color: const Color(0xFF0288D1), // Deep Royal Blue
          harakat: "Pantulan Kuat",
          description:
              "Huruf Qalqalah (ق ط ب ج د) berada di akhir kata dan dibaca sukun karena waqaf (berhenti).",
          recitationGuide:
              "Hentikan bacaan pada huruf tersebut dengan memantulkan suaranya secara tegas, jelas, dan memantul kuat.",
        );

      case TajweedRule.madLazim:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Lazim (Mutsaqqal / Mukhaffaf)",
          category: "Hukum Mad (Panjang)",
          arabicSample: sample,
          color: const Color(0xFFB71C1C), // Deep Crimson / Marun
          harakat: "Wajib 6 Harakat",
          description:
              "Huruf Mad bertemu dengan huruf bertasydid atau sukun asli. Wajib dipanjangkan sepanjang 6 harakat.",
          recitationGuide:
              "Panjangkan nada secara konsisten sepanjang 6 ketukan harakat (kira-kira 3 alif penuh).",
        );

      case TajweedRule.madWajibMuttasil:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Wajib Muttasil",
          category: "Hukum Mad (Panjang)",
          arabicSample: sample,
          color: const Color(0xFFE53935), // Red
          harakat: "4 - 5 Harakat",
          description:
              "Huruf Mad bertemu Hamzah dalam SATU KATA yang sama bersambung. Wajib dipanjangkan 4 sampai 5 harakat.",
          recitationGuide:
              "Tahan dan panjangkan nada bacaan selama 4 sampai 5 ketukan harakat secara teratur.",
        );

      case TajweedRule.madJaizMunfasil:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Jaiz Munfasil",
          category: "Hukum Mad (Panjang)",
          arabicSample: sample,
          color: const Color(0xFFFF5722), // Coral Red
          harakat: "4 - 5 Harakat",
          description:
              "Huruf Mad di akhir suatu kata bertemu Hamzah di awal kata berikutnya. Boleh dipanjangkan 4 sampai 5 harakat.",
          recitationGuide:
              "Panjangkan bacaan selama 4 atau 5 ketukan harakat sebelum melanjutkan ke kata berikutnya.",
        );

      case TajweedRule.madAridhLissukun:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad 'Aridh Lissukun",
          category: "Hukum Mad (Panjang)",
          arabicSample: sample,
          color: const Color(0xFFEC407A), // Rose Pink
          harakat: "2, 4, atau 6 Harakat",
          description:
              "Huruf Mad sebelum huruf terakhir dari kata yang disukunkan karena berhenti (waqaf). Boleh dibaca 2, 4, atau 6 harakat.",
          recitationGuide:
              "Pilih salah satu durasi: 2 ketukan (pendek), 4 ketukan (sedang), atau 6 ketukan (panjang) secara konsisten.",
        );

      case TajweedRule.alifLamSyamsiyah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Alif Lam Syamsiyah",
          category: "Alif Lam Syamsiyah",
          arabicSample: sample,
          color: const Color(0xFF78909C), // Slate Grey (Silent)
          harakat: "Huruf Lam Dilebur",
          description:
              "Huruf Lam tidak dilafalkan (dileburkan) dan langsung masuk ke huruf syamsiyah bertasydid berikutnya.",
          recitationGuide:
              "Jangan lafalkan huruf Lam, melainkan langsung tekan makhraj huruf bertasydid berikutnya.",
        );
    }
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// 3. TAJWEED PRESS & HOLD RECOGNIZER
// ══════════════════════════════════════════════════════════════════════════════

/// Gesture recognizer yang mendeteksi sentuhan cepat maupun tekan tahan (~280ms),
/// serta otomatis membatalkan aksi bila jari pengguna sedang melakukan scroll / swipe.
class TajweedPressRecognizer extends OneSequenceGestureRecognizer {
  final VoidCallback onTrigger;
  Timer? _timer;
  bool _triggered = false;
  Offset? _downPos;

  TajweedPressRecognizer({required this.onTrigger});

  @override
  void addPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    _downPos = event.position;
    _triggered = false;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 280), () {
      if (!_triggered) {
        _triggered = true;
        onTrigger();
      }
    });
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (_downPos != null && (event.position - _downPos!).distance > 15.0) {
        // Pengguna sedang swipe/scroll halaman
        _timer?.cancel();
        stopTrackingPointer(event.pointer);
      }
    } else if (event is PointerUpEvent) {
      _timer?.cancel();
      if (!_triggered) {
        _triggered = true;
        onTrigger();
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      _timer?.cancel();
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  String get debugDescription => 'TajweedPressRecognizer';

  @override
  void didStopTrackingLastPointer(int pointer) {
    _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// 4. FLOATING TAJWEED BUBBLE / MODAL SHEET
// ══════════════════════════════════════════════════════════════════════════════

class TajweedBubble {
  static void show(BuildContext context, TajweedInfo info) {
    if (AppSettings().hapticEnabled) {
      HapticFeedback.mediumImpact();
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _TajweedBubbleSheet(info: info),
    );
  }
}

class _TajweedBubbleSheet extends StatelessWidget {
  final TajweedInfo info;

  const _TajweedBubbleSheet({required this.info});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final isDark = settings.isDarkMode;
    final surface = settings.surfaceColor;
    final textColor = settings.textColor;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: (isDark ? const Color(0xFF1B201C) : Colors.white)
                    .withOpacity(isDark ? 0.92 : 0.96),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: info.color.withOpacity(0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.5 : 0.1),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: info.color.withOpacity(0.12),
                    blurRadius: 24,
                    spreadRadius: -2,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Micro Top Handle
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: textColor.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Top Header: Category Tag & Close
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: info.color.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: info.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              info.category.toUpperCase(),
                              style: TextStyle(
                                color: info.color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          if (settings.hapticEnabled) {
                            HapticFeedback.lightImpact();
                          }
                          Navigator.pop(context);
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: textColor.withOpacity(0.06),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: textColor.withOpacity(0.6),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Luminous Floating Arabic Calligraphy
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          info.color.withOpacity(isDark ? 0.16 : 0.08),
                          info.color.withOpacity(isDark ? 0.04 : 0.02),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: info.color.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        info.arabicSample,
                        textAlign: TextAlign.center,
                        style: settings.getArabicStyle(
                          fontSize: 34,
                          color: info.color,
                          fontWeight: FontWeight.bold,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title & Harakat Badge Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          info.ruleName,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.08)
                              : Colors.black.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          info.harakat,
                          style: TextStyle(
                            color: textColor.withOpacity(0.85),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Natural Explanation Prose
                  Text(
                    info.description,
                    style: TextStyle(
                      color: textColor.withOpacity(0.8),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Pronunciation Guidance Pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? surface.withOpacity(0.6)
                          : const Color(0xFFF7F8F7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: textColor.withOpacity(0.08),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          color: info.color,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            info.recitationGuide,
                            style: TextStyle(
                              color: textColor.withOpacity(0.75),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// 5. ACCURATE TAJWEED PARSER & HIGHLIGHTER ENGINE
// ══════════════════════════════════════════════════════════════════════════════

class _TajweedMatch {
  final int start;
  final int end;
  final TajweedRule rule;
  final String sample;

  _TajweedMatch({
    required this.start,
    required this.end,
    required this.rule,
    required this.sample,
  });
}

class TajweedHighlighter {
  // Letters definitions
  static const Set<String> _qalqalahLetters = {'ق', 'ط', 'ب', 'ج', 'د'};
  static const Set<String> _syamsiyahLetters = {
    'ت', 'ث', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ل', 'ن'
  };
  static const Set<String> _ikhfaLetters = {
    'ت', 'ث', 'ج', 'د', 'ذ', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ف', 'ق', 'ك'
  };
  static const Set<String> _idghamGhunnahLetters = {'ي', 'ن', 'م', 'و'};
  static const Set<String> _idghamBilaghunnahLetters = {'ل', 'ر'};
  static const Set<String> _waqfMarks = {
    'ۙ', 'ۗ', 'ۖ', 'ۜ', 'ۘ', '۠', 'ۚ', 'ۛ', '۩', 'ࣖ', 'ە'
  };

  /// Builds a complete [TextSpan] with colored tajweed segments and interactive tap/hold handlers.
  static TextSpan highlight(
    String arabicText, {
    required TextStyle baseStyle,
    BuildContext? context,
  }) {
    final spans = buildSpans(arabicText, baseStyle: baseStyle, context: context);
    return TextSpan(children: spans);
  }

  /// Builds a list of [InlineSpan]s suitable for either direct Text.rich or Mushaf pagination.
  static List<InlineSpan> buildSpans(
    String arabicText, {
    required TextStyle baseStyle,
    BuildContext? context,
  }) {
    if (arabicText.trim().isEmpty) {
      return [TextSpan(text: arabicText, style: baseStyle)];
    }

    final matches = _findMatches(arabicText);

    if (matches.isEmpty) {
      return [TextSpan(text: arabicText, style: baseStyle)];
    }

    // Sort and resolve overlaps
    matches.sort((a, b) => a.start.compareTo(b.start));

    final spans = <InlineSpan>[];
    int cursor = 0;

    for (final m in matches) {
      if (m.start < cursor) {
        continue; // skip overlapping
      }

      // 1. Plain text before match
      if (m.start > cursor) {
        spans.add(TextSpan(
          text: arabicText.substring(cursor, m.start),
          style: baseStyle,
        ));
      }

      // 2. Tajweed matched text
      final matchedText = arabicText.substring(m.start, m.end);
      final info = TajweedInfo.create(m.rule, m.sample);

      spans.add(TextSpan(
        text: matchedText,
        style: baseStyle.copyWith(
          color: info.color,
          fontWeight: FontWeight.bold,
        ),
        recognizer: context != null
            ? TajweedPressRecognizer(
                onTrigger: () => TajweedBubble.show(context, info),
              )
            : null,
      ));

      cursor = m.end;
    }

    // Trailing plain text
    if (cursor < arabicText.length) {
      spans.add(TextSpan(
        text: arabicText.substring(cursor),
        style: baseStyle,
      ));
    }

    return spans;
  }

  /// Accurate multi-pass parser finding Tajweed rules across standard Arabic script
  static List<_TajweedMatch> _findMatches(String text) {
    final matches = <_TajweedMatch>[];
    final length = text.length;

    // Helper: Find next non-space letter after index
    int nextConsonantIndex(int from) {
      for (int i = from; i < length; i++) {
        final c = text[i];
        if (c == ' ') continue;
        // Skip harakat
        final code = c.codeUnitAt(0);
        if ((code >= 0x064B && code <= 0x065F) ||
            code == 0x0670 ||
            code == 0x0653 ||
            code == 0x06E4 ||
            code == 0x06E2) {
          continue;
        }
        return i;
      }
      return -1;
    }

    for (int i = 0; i < length; i++) {
      final ch = text[i];

      // ───────────────────────────────────────────────────────────────────────
      // 1. ALIF LAM SYAMSIYAH
      // ───────────────────────────────────────────────────────────────────────
      if ((ch == 'ا' || ch == 'أ' || ch == 'ٱ') && i + 1 < length && text[i + 1] == 'ل') {
        final nextIdx = nextConsonantIndex(i + 2);
        if (nextIdx != -1) {
          final nextLetter = text[nextIdx];
          // Check if followed by Syamsiyah letter with Shaddah (\u0651)
          if (_syamsiyahLetters.contains(nextLetter)) {
            bool hasShaddah = false;
            for (int k = nextIdx + 1; k < length && k <= nextIdx + 3; k++) {
              if (text.codeUnitAt(k) == 0x0651) {
                hasShaddah = true;
                break;
              }
            }
            if (hasShaddah) {
              final end = nextIdx + (nextIdx + 2 <= length ? 2 : 1);
              matches.add(_TajweedMatch(
                start: i + 1, // Highlight the silent Lam
                end: end,
                rule: TajweedRule.alifLamSyamsiyah,
                sample: text.substring(i, end),
              ));
              i = end - 1;
              continue;
            }
          }
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 2. HUKUM MIM MATI (IDGHAM MIMI & IKHFA SYAFAWI)
      // ───────────────────────────────────────────────────────────────────────
      if (ch == 'م') {
        bool isMimSakin = false;
        int afterMim = i + 1;
        if (afterMim < length &&
            (text.codeUnitAt(afterMim) == 0x0652 || text.codeUnitAt(afterMim) == 0x06E1)) {
          isMimSakin = true;
          afterMim++;
        } else if (afterMim < length && text[afterMim] == ' ') {
          // Unvowelled mim at end of word
          isMimSakin = true;
        }

        if (isMimSakin) {
          final nextIdx = nextConsonantIndex(afterMim);
          if (nextIdx != -1) {
            final nextChar = text[nextIdx];
            if (nextChar == 'م') {
              // IDGHAM MIMI (Mutamatsilain)
              int end = nextIdx + 1;
              while (end < length && _isDiacritic(text.codeUnitAt(end))) {
                end++;
              }
              matches.add(_TajweedMatch(
                start: i,
                end: end,
                rule: TajweedRule.idghamMimi,
                sample: text.substring(i, end),
              ));
              i = end - 1;
              continue;
            } else if (nextChar == 'ب') {
              // IKHFA SYAFAWI
              int end = nextIdx + 1;
              while (end < length && _isDiacritic(text.codeUnitAt(end))) {
                end++;
              }
              matches.add(_TajweedMatch(
                start: i,
                end: end,
                rule: TajweedRule.ikhfaSyafawi,
                sample: text.substring(i, end),
              ));
              i = end - 1;
              continue;
            }
          }
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 3. GHUNNAH MUSYADDADAH (نّ & مّ)
      // ───────────────────────────────────────────────────────────────────────
      if (ch == 'ن' || ch == 'م') {
        if (i + 1 < length && text.codeUnitAt(i + 1) == 0x0651) {
          int end = i + 2;
          while (end < length && _isDiacritic(text.codeUnitAt(end))) {
            end++;
          }
          matches.add(_TajweedMatch(
            start: i,
            end: end,
            rule: TajweedRule.ghunnahMusyaddadah,
            sample: text.substring(i, end),
          ));
          i = end - 1;
          continue;
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 4. HUKUM NUN MATI & TANWIN (IQLAB, IDGHAM, IKHFA)
      // ───────────────────────────────────────────────────────────────────────
      bool isNunSakin = false;
      bool isTanwin = false;
      int matchStart = i;
      int nextLetterSearchFrom = i + 1;

      if (ch == 'ن') {
        if (i + 1 < length &&
            (text.codeUnitAt(i + 1) == 0x0652 || text.codeUnitAt(i + 1) == 0x06E1)) {
          isNunSakin = true;
          nextLetterSearchFrom = i + 2;
        } else if (i + 1 < length && (text[i + 1] == ' ' || text.codeUnitAt(i + 1) == 0x06E2)) {
          isNunSakin = true;
          nextLetterSearchFrom = i + (text.codeUnitAt(i + 1) == 0x06E2 ? 2 : 1);
        }
      } else {
        final code = ch.codeUnitAt(0);
        if (code == 0x064B || code == 0x064D || code == 0x064C) {
          isTanwin = true;
          matchStart = (i > 0) ? i - 1 : i; // include base consonant
          nextLetterSearchFrom = i + 1;
        }
      }

      if (isNunSakin || isTanwin) {
        final nextIdx = nextConsonantIndex(nextLetterSearchFrom);
        if (nextIdx != -1) {
          final nextChar = text[nextIdx];
          // Check for small meem (Iqlab sign \u06E2) anywhere between
          bool hasSmallMeem = false;
          for (int s = matchStart; s < nextIdx; s++) {
            if (text.codeUnitAt(s) == 0x06E2) {
              hasSmallMeem = true;
              break;
            }
          }

          if (nextChar == 'ب' || hasSmallMeem) {
            // IQLAB
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: matchStart,
              end: end,
              rule: TajweedRule.iqlab,
              sample: text.substring(matchStart, end),
            ));
            i = end - 1;
            continue;
          } else if (_idghamGhunnahLetters.contains(nextChar)) {
            // IDGHAM BIGHUNNAH
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: matchStart,
              end: end,
              rule: TajweedRule.idghamBighunnah,
              sample: text.substring(matchStart, end),
            ));
            i = end - 1;
            continue;
          } else if (_idghamBilaghunnahLetters.contains(nextChar)) {
            // IDGHAM BILAGHUNNAH
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: matchStart,
              end: end,
              rule: TajweedRule.idghamBilaghunnah,
              sample: text.substring(matchStart, end),
            ));
            i = end - 1;
            continue;
          } else if (_ikhfaLetters.contains(nextChar)) {
            // IKHFA' HAQIQI
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: matchStart,
              end: end,
              rule: TajweedRule.ikhfaHaqiqi,
              sample: text.substring(matchStart, end),
            ));
            i = end - 1;
            continue;
          }
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 5. HUKUM MAD (MAD LAZIM, MAD WAJIB MUTTASIL, MAD JAIZ MUNFASIL)
      // ───────────────────────────────────────────────────────────────────────
      final code = ch.codeUnitAt(0);
      if (code == 0x0653 || code == 0x06E4) {
        // Maddah mark detected
        final baseStart = (i > 0) ? i - 1 : i;
        int nextIdx = i + 1;
        while (nextIdx < length && (text[nextIdx] == ' ' || _isDiacritic(text.codeUnitAt(nextIdx)))) {
          nextIdx++;
        }

        if (nextIdx < length) {
          final nextC = text[nextIdx];
          // Check if followed by Shaddah
          bool hasShaddahAfter = false;
          for (int s = nextIdx; s < length && s <= nextIdx + 3; s++) {
            if (text.codeUnitAt(s) == 0x0651) {
              hasShaddahAfter = true;
              break;
            }
          }

          if (hasShaddahAfter) {
            // MAD LAZIM
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: baseStart,
              end: end,
              rule: TajweedRule.madLazim,
              sample: text.substring(baseStart, end),
            ));
            i = end - 1;
            continue;
          } else if (nextC == 'ء' || nextC == 'أ' || nextC == 'إ' || nextC == 'ئ' || nextC == 'ؤ') {
            final hasSpaceBetween = text.substring(i + 1, nextIdx).contains(' ');
            final rule = hasSpaceBetween
                ? TajweedRule.madJaizMunfasil
                : TajweedRule.madWajibMuttasil;
            int end = nextIdx + 1;
            while (end < length && _isDiacritic(text.codeUnitAt(end))) {
              end++;
            }
            matches.add(_TajweedMatch(
              start: baseStart,
              end: end,
              rule: rule,
              sample: text.substring(baseStart, end),
            ));
            i = end - 1;
            continue;
          } else {
            // General Mad Jaiz Munfasil / Muttasil fallback
            matches.add(_TajweedMatch(
              start: baseStart,
              end: i + 1,
              rule: TajweedRule.madJaizMunfasil,
              sample: text.substring(baseStart, i + 1),
            ));
            continue;
          }
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 6. QALQALAH (SUGHRA & KUBRA)
      // ───────────────────────────────────────────────────────────────────────
      if (_qalqalahLetters.contains(ch)) {
        bool hasSukun = false;
        int end = i + 1;
        while (end < length && _isDiacritic(text.codeUnitAt(end))) {
          if (text.codeUnitAt(end) == 0x0652 || text.codeUnitAt(end) == 0x06E1) {
            hasSukun = true;
          }
          end++;
        }

        // Check if at end of verse or before waqf
        bool isAtWaqf = false;
        int checkWaqf = end;
        while (checkWaqf < length && (text[checkWaqf] == ' ' || _isDiacritic(text.codeUnitAt(checkWaqf)))) {
          checkWaqf++;
        }
        if (checkWaqf >= length || (checkWaqf < length && _waqfMarks.contains(text[checkWaqf]))) {
          isAtWaqf = true;
        }

        if (isAtWaqf) {
          // QALQALAH KUBRA
          matches.add(_TajweedMatch(
            start: i,
            end: end,
            rule: TajweedRule.qalqalahKubra,
            sample: text.substring(i, end),
          ));
          i = end - 1;
          continue;
        } else if (hasSukun) {
          // QALQALAH SUGHRA
          matches.add(_TajweedMatch(
            start: i,
            end: end,
            rule: TajweedRule.qalqalahSughra,
            sample: text.substring(i, end),
          ));
          i = end - 1;
          continue;
        }
      }

      // ───────────────────────────────────────────────────────────────────────
      // 7. MAD 'ARIDH LISSUKUN (AT VERSE END / WAQF)
      // ───────────────────────────────────────────────────────────────────────
      if (ch == 'ي' || ch == 'و' || ch == 'ا' || ch == 'ى') {
        int nextIdx = i + 1;
        while (nextIdx < length && _isDiacritic(text.codeUnitAt(nextIdx))) {
          nextIdx++;
        }
        // One consonant after mad letter
        if (nextIdx < length && !_isDiacritic(text.codeUnitAt(nextIdx)) && text[nextIdx] != ' ') {
          int afterLastConsonant = nextIdx + 1;
          while (afterLastConsonant < length &&
              (text[afterLastConsonant] == ' ' || _isDiacritic(text.codeUnitAt(afterLastConsonant)))) {
            afterLastConsonant++;
          }
          if (afterLastConsonant >= length ||
              (afterLastConsonant < length && _waqfMarks.contains(text[afterLastConsonant]))) {
            matches.add(_TajweedMatch(
              start: i,
              end: afterLastConsonant < length ? afterLastConsonant : length,
              rule: TajweedRule.madAridhLissukun,
              sample: text.substring(i, afterLastConsonant < length ? afterLastConsonant : length),
            ));
            i = (afterLastConsonant < length ? afterLastConsonant : length) - 1;
            continue;
          }
        }
      }
    }

    return matches;
  }

  static bool _isDiacritic(int code) {
    return (code >= 0x064B && code <= 0x065F) ||
        code == 0x0670 ||
        code == 0x0653 ||
        code == 0x06E4 ||
        code == 0x06E2 ||
        code == 0x06E1 ||
        code == 0x0658;
  }
}

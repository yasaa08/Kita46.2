import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/haptic_service.dart';
import '../app_settings.dart';
import 'search_helper.dart';

// ══════════════════════════════════════════════════════════════════════════════
// 0. NORMALISASI NAMA SURAH STANDAR KEMENAG RI & ALIAS PENCARIAN
// ══════════════════════════════════════════════════════════════════════════════

const Map<int, String> _indonesianSurahNames = {
  1: 'Al-Fatihah',
  2: 'Al-Baqarah',
  3: "Ali 'Imran",
  4: "An-Nisa'",
  5: "Al-Ma'idah",
  6: "Al-An'am",
  7: "Al-A'raf",
  8: 'Al-Anfal',
  9: 'At-Taubah',
  10: 'Yunus',
  11: 'Hud',
  12: 'Yusuf',
  13: "Ar-Ra'd",
  14: 'Ibrahim',
  15: 'Al-Hijr',
  16: 'An-Nahl',
  17: "Al-Isra'",
  18: 'Al-Kahf',
  19: 'Maryam',
  20: 'Taha',
  21: "Al-Anbiya'",
  22: 'Al-Hajj',
  23: "Al-Mu'minun",
  24: 'An-Nur',
  25: 'Al-Furqan',
  26: "Asy-Syu'ara'",
  27: 'An-Naml',
  28: 'Al-Qasas',
  29: "Al-'Ankabut",
  30: 'Ar-Rum',
  31: 'Luqman',
  32: 'As-Sajdah',
  33: 'Al-Ahzab',
  34: "Saba'",
  35: 'Fatir',
  36: 'Ya-Sin',
  37: 'As-Saffat',
  38: 'Sad',
  39: 'Az-Zumar',
  40: "Al-Mu'min",
  41: 'Fussilat',
  42: 'Asy-Syura',
  43: 'Az-Zukhruf',
  44: 'Ad-Dukhan',
  45: 'Al-Jasiyah',
  46: 'Al-Ahqaf',
  47: 'Muhammad',
  48: 'Al-Fath',
  49: 'Al-Hujurat',
  50: 'Qaf',
  51: 'Az-Zariyat',
  52: 'At-Tur',
  53: 'An-Najm',
  54: 'Al-Qamar',
  55: 'Ar-Rahman',
  56: "Al-Waqi'ah",
  57: 'Al-Hadid',
  58: 'Al-Mujadalah',
  59: 'Al-Hasyr',
  60: 'Al-Mumtahanah',
  61: 'As-Saff',
  62: "Al-Jumu'ah",
  63: 'Al-Munafiqun',
  64: 'At-Taghabun',
  65: 'At-Talaq',
  66: 'At-Tahrim',
  67: 'Al-Mulk',
  68: 'Al-Qalam',
  69: 'Al-Haqqah',
  70: "Al-Ma'arij",
  71: 'Nuh',
  72: 'Al-Jinn',
  73: 'Al-Muzzammil',
  74: 'Al-Muddassir',
  75: 'Al-Qiyamah',
  76: 'Al-Insan',
  77: 'Al-Mursalat',
  78: "An-Naba'",
  79: "An-Nazi'at",
  80: "'Abasa",
  81: 'At-Takwir',
  82: 'Al-Infitar',
  83: 'Al-Mutaffifin',
  84: 'Al-Insyiqaq',
  85: 'Al-Buruj',
  86: 'At-Tariq',
  87: "Al-A'la",
  88: 'Al-Ghasyiyah',
  89: 'Al-Fajr',
  90: 'Al-Balad',
  91: 'Asy-Syams',
  92: 'Al-Lail',
  93: 'Ad-Dhuha',
  94: 'Asy-Syarh',
  95: 'At-Tin',
  96: "Al-'Alaq",
  97: 'Al-Qadr',
  98: 'Al-Bayyinah',
  99: 'Az-Zalzalah',
  100: "Al-'Adiyat",
  101: "Al-Qari'ah",
  102: 'At-Takasur',
  103: "Al-'Asr",
  104: 'Al-Humazah',
  105: 'Al-Fil',
  106: 'Quraisy',
  107: "Al-Ma'un",
  108: 'Al-Kausar',
  109: 'Al-Kafirun',
  110: 'An-Nasr',
  111: 'Al-Lahab',
  112: 'Al-Ikhlas',
  113: 'Al-Falaq',
  114: 'An-Nas',
};

const Map<int, List<String>> _surahSearchAliases = {
  3: ['al imran', 'ali imran', 'imran'],
  17: ['bani israil', 'isra', "al-isra'"],
  18: ['al kahfi', 'kahfi', 'al-kahf'],
  36: ['yasin', 'yaasin', 'ya-sin'],
  40: ['ghafir', 'gafir', "al-mu'min", 'al mumin', 'mukmin', 'mumin'],
  41: ['fussilat', 'fushilat', 'ha mim', 'hamim'],
  56: ['al waqiah', 'waqiah'],
  64: ['at tagabun', 'al tagabun', 'at-taghabun', 'taghabun', 'tagabun'],
  68: ['nun', 'qalam', 'al-qalam'],
  69: ['al haqoh', 'al haqah', 'al-haqqah', 'haqqah'],
  76: ['ad-dahr', 'dahr', 'al-insan', 'insan'],
  93: ['ad-duha', 'ad-dhuha', 'dhuha', 'duha'],
  94: ['al-insyirah', 'insyirah', 'alam nasyrah', 'asy-syarh'],
  111: ['al-masad', 'masad', 'lahab', 'al-lahab', 'tabbat'],
};

/// Mengembalikan nama surah standar Kementerian Agama RI (Indonesia)
/// berdasarkan nomor surah (1–114), dengan fallback ke [defaultName].
String getIndonesianSurahName(int surahNumber, String defaultName) {
  return _indonesianSurahNames[surahNumber] ?? defaultName;
}

/// Mencocokkan query pencarian surah secara fleksibel terhadap:
/// 1. Nama surah standar Indonesia (Kemenag RI)
/// 2. Nama surah asli dari aset JSON ([surahName])
/// 3. Alias populer masyarakat Indonesia & mushaf Timur Tengah
bool matchesSurahQuery(int surahNumber, String surahName, String query) {
  final qTrim = query.trim();
  if (qTrim.isEmpty) return true;

  final indoName = getIndonesianSurahName(surahNumber, surahName);

  // 1. Cocokkan terhadap nama standar Indonesia dan nama bawaan JSON
  if (SearchHelper.matchesSurah(
    qTrim,
    surahNumber: surahNumber,
    surahName: indoName,
  )) {
    return true;
  }

  if (surahName.isNotEmpty &&
      surahName != indoName &&
      SearchHelper.matchesSurah(
        qTrim,
        surahNumber: surahNumber,
        surahName: surahName,
      )) {
    return true;
  }

  // 2. Cocokkan terhadap alias populer surah
  final aliases = _surahSearchAliases[surahNumber];
  if (aliases != null) {
    final qNorm = SearchHelper.normalize(qTrim);
    final qCompact = SearchHelper.toCompact(qNorm);
    for (final alias in aliases) {
      if (SearchHelper.matchesSurah(
        qTrim,
        surahNumber: surahNumber,
        surahName: alias,
      )) {
        return true;
      }
      final aNorm = SearchHelper.normalize(alias);
      final aCompact = SearchHelper.toCompact(aNorm);
      if (qCompact.isNotEmpty && aCompact.contains(qCompact)) {
        return true;
      }
    }
  }

  return false;
}

// ══════════════════════════════════════════════════════════════════════════════
// 1. TRANSLITERASI ARAB KE LATIN INDONESIA STANDAR (KEMENAG)
// ══════════════════════════════════════════════════════════════════════════════

class QuranTransliterator {
  static const Map<String, String> _consonants = {
    'ا': '',
    'ٱ': '',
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
    'ـ': '',
  };

  static bool _isArabicMark(int code) {
    return (code >= 0x064B && code <= 0x065F) ||
        code == 0x0670 ||
        (code >= 0x06D6 && code <= 0x06ED) ||
        (code >= 0x08D0 && code <= 0x08FF);
  }

  static bool _hasOwnVowelOrShaddah(List<int> runes, int startIndex) {
    int k = startIndex;
    while (k < runes.length && _isArabicMark(runes[k])) {
      final m = runes[k];
      if (m == 0x0651 ||
          m == 0x064E ||
          m == 0x0650 ||
          m == 0x064F ||
          m == 0x064B ||
          m == 0x064D ||
          m == 0x064C ||
          m == 0x0654 ||
          m == 0x0655 ||
          m == 0x0670) {
        return true;
      }
      k++;
    }
    return false;
  }

  /// Membersihkan teks transliterasi Latin dari tag HTML, HTML entities,
  /// karakter kontrol/replacement Unicode (`\uFFFC`, `\uFFFD`, dll.), serta
  /// sisa tanda baca/harakat Arab agar tidak muncul kotak silang (☒).
  static String cleanTransliteration(String text) {
    if (text.isEmpty) return '';
    return text
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&lsquo;', "'")
        .replaceAll('&rsquo;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F\uFFFD\uFFFC]'), '')
        .replaceAll(
            RegExp(
                r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF\u200B-\u200F\uFEFF]'),
            '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Mengonversi ayat Al-Qur'an berharakat menjadi transliterasi Latin yang rapi
  static String toLatin(String arabic) {
    if (arabic.trim().isEmpty) return '';

    // Jika input sudah berupa teks Latin ber-HTML/entities, bersihkan langsung
    final hasArabicChars =
        RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]').hasMatch(arabic);
    if (!hasArabicChars) {
      return cleanTransliteration(arabic);
    }

    // Bersihkan tag HTML, karakter kontrol/replacement, tanda waqaf & nomor ayat dekoratif
    final clean = arabic
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(
            RegExp(
                r'[\u0000-\u001F\u007F-\u009F\uFFFD\uFFFC\u200B-\u200F\uFEFF]'),
            '')
        .replaceAll(
            RegExp(
                r'[\u0600-\u061E\u06D4-\u06ED\u08D0-\u08FF\uFD3E\uFD3F0-9\u0660-\u0669]'),
            '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final buffer = StringBuffer();
    final runes = clean.runes.toList();
    final length = runes.length;

    for (int i = 0; i < length; i++) {
      final code = runes[i];
      final ch = String.fromCharCode(code);

      if (ch == ' ') {
        buffer.write(' ');
        continue;
      }

      if (_isArabicMark(code)) {
        continue;
      }

      // Deteksi Lafadz Allah
      if (ch == 'ل' && i + 4 < length) {
        final slice =
            String.fromCharCodes(runes.sublist(i, (i + 6).clamp(0, length)));
        if (slice.startsWith('للّٰه') || slice.startsWith('لَّه')) {
          final baseLen = slice.startsWith('للّٰه') ? 5 : 4;
          int end = i + baseLen;
          String ending = '';
          while (end < length && _isArabicMark(runes[end])) {
            final m = runes[end];
            if (m == 0x0650) {
              ending = 'i';
            } else if (m == 0x064E) {
              ending = 'a';
            } else if (m == 0x064F) {
              ending = 'u';
            }
            end++;
          }
          buffer.write('llāh$ending');
          i = end - 1;
          continue;
        }
      }

      bool hasTasydid = false;
      bool hasHamzaMark = false;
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
        } else if (mark == 0x0656) {
          vowel = 'ī';
          hasMad = true;
        } else if (mark == 0x0657) {
          vowel = 'ū';
          hasMad = true;
        } else if (mark == 0x0654 || mark == 0x0655) {
          hasHamzaMark = true;
        } else if (mark == 0x0653 || mark == 0x06E4) {
          hasMad = true;
        } else if (_isArabicMark(mark)) {
          // Abaikan tanda tajwid/waqaf tambahan agar tidak bocor menjadi kotak ☒
        } else {
          break;
        }
        j++;
      }

      String latinConsonant = _consonants[ch] ?? ch;
      if ((ch == 'ـ' || ch == 'ا') && hasHamzaMark && latinConsonant.isEmpty) {
        latinConsonant = (i == 0 || runes[i - 1] == 0x20) ? '' : "'";
      }

      // Alif / Alif Waslah di awal kata sebelum Lam tanpa harakat -> 'a' (misal: alladzīna)
      final isWordStart = i == 0 || runes[i - 1] == 0x20;
      if (isWordStart && (ch == 'ا' || ch == 'ٱ') && vowel == null && j < length) {
        final nextC = String.fromCharCode(runes[j]);
        if (nextC == 'ل') {
          vowel = 'a';
        }
      }

      if (hasTasydid && latinConsonant.isNotEmpty) {
        latinConsonant = '$latinConsonant$latinConsonant';
      }

      if (j < length && !hasMad && vowel != null) {
        final nextChar = String.fromCharCode(runes[j]);
        if ((vowel == 'a' && (nextChar == 'ا' || nextChar == 'ى') ||
                vowel == 'i' && nextChar == 'ي' ||
                vowel == 'u' && nextChar == 'و') &&
            !_hasOwnVowelOrShaddah(runes, j + 1)) {
          if (vowel == 'a') {
            vowel = 'ā';
          } else if (vowel == 'i') {
            vowel = 'ī';
          } else if (vowel == 'u') {
            vowel = 'ū';
          }
          j++;
          while (j < length && _isArabicMark(runes[j])) {
            j++;
          }
        }
      }

      buffer.write(latinConsonant);
      if (vowel != null) {
        buffer.write(vowel);
      }

      i = j - 1;
    }

    return cleanTransliteration(buffer.toString()).replaceAll("''", "'");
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
          category: "Hukum Ghunnah",
          arabicSample: sample,
          color: const Color(0xFF2ECC71), // Emerald Green
          harakat: "2 Harakat",
          description:
              "Tahan getaran dengung di pangkal hidung pada huruf Nun atau Mim bertasydid selama 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.idghamMimi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Mimi",
          category: "Hukum Mim Mati",
          arabicSample: sample,
          color: const Color(0xFF7FA99B), // Muted Sage Teal
          harakat: "2 Harakat",
          description:
              "Leburkan Mim sukun ke huruf Mim berikutnya dengan merapatkan bibir dan menahan dengung 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.ikhfaSyafawi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Ikhfa' Syafawi",
          category: "Hukum Mim Mati",
          arabicSample: sample,
          color: const Color(0xFFCFA67E), // Muted Warm Sand Orange
          harakat: "2 Harakat",
          description:
              "Samarkan bunyi Mim sukun saat bertemu Ba dengan mempertemukan bibir secara ringan disertai dengung 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.iqlab:
        return TajweedInfo(
          rule: rule,
          ruleName: "Iqlab",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF7CA7B5), // Muted Slate Teal
          harakat: "2 Harakat",
          description:
              "Ubah bunyi Nun sukun atau tanwin menjadi Mim samar saat bertemu Ba, lalu tahan dengung 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.idghamBighunnah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Bighunnah",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF88B09A), // Muted Soft Sage
          harakat: "2 Harakat",
          description:
              "Leburkan bunyi Nun sukun atau tanwin ke huruf berikutnya sambil menahan dengung di pangkal hidung selama 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.idghamBilaghunnah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Idgham Bilaghunnah",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFF9AA4AB), // Muted Silver Slate
          harakat: "Tanpa Dengung",
          description:
              "Masukkan bunyi Nun sukun atau tanwin langsung ke huruf Lam atau Ra dengan jelas tanpa dengung.",
          recitationGuide: "",
        );

      case TajweedRule.ikhfaHaqiqi:
        return TajweedInfo(
          rule: rule,
          ruleName: "Ikhfa' Haqiqi",
          category: "Hukum Nun Mati & Tanwin",
          arabicSample: sample,
          color: const Color(0xFFD1B085), // Muted Ochre Amber
          harakat: "2 Harakat",
          description:
              "Samarkan bunyi Nun sukun atau tanwin menuju makhraj huruf berikutnya sambil mendengung selama 2 harakat.",
          recitationGuide: "",
        );

      case TajweedRule.qalqalahSughra:
        return TajweedInfo(
          rule: rule,
          ruleName: "Qalqalah Sughra",
          category: "Qalqalah",
          arabicSample: sample,
          color: const Color(0xFF87A7BE), // Muted Dusty Sky
          harakat: "Pantulan Ringan",
          description:
              "Pantulkan bunyi huruf sukun di tengah bacaan secara ringan dan mengalir tanpa terputus.",
          recitationGuide: "",
        );

      case TajweedRule.qalqalahKubra:
        return TajweedInfo(
          rule: rule,
          ruleName: "Qalqalah Kubra",
          category: "Qalqalah",
          arabicSample: sample,
          color: const Color(0xFF6F93AE), // Muted Steel Blue
          harakat: "Pantulan Kuat",
          description:
              "Hentikan bacaan di akhir kata dengan pantulan suara yang jelas dan kuat.",
          recitationGuide: "",
        );

      case TajweedRule.madLazim:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Lazim",
          category: "Hukum Mad",
          arabicSample: sample,
          color: const Color(0xFFB37A78), // Muted Deep Clay
          harakat: "6 Harakat",
          description:
              "Panjangkan bacaan secara stabil sepanjang 6 harakat sebelum masuk ke huruf bertasydid atau sukun.",
          recitationGuide: "",
        );

      case TajweedRule.madWajibMuttasil:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Wajib Muttasil",
          category: "Hukum Mad",
          arabicSample: sample,
          color: const Color(0xFFC48682), // Muted Terracotta Rose
          harakat: "4–5 Harakat",
          description:
              "Panjangkan bacaan 4 sampai 5 harakat karena huruf mad bertemu hamzah dalam satu kata.",
          recitationGuide: "",
        );

      case TajweedRule.madJaizMunfasil:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad Jaiz Munfasil",
          category: "Hukum Mad",
          arabicSample: sample,
          color: const Color(0xFFC9967F), // Muted Warm Coral Clay
          harakat: "4–5 Harakat",
          description:
              "Panjangkan bacaan 4 sampai 5 harakat saat huruf mad di akhir kata bertemu hamzah di awal kata berikutnya.",
          recitationGuide: "",
        );

      case TajweedRule.madAridhLissukun:
        return TajweedInfo(
          rule: rule,
          ruleName: "Mad 'Aridh Lissukun",
          category: "Hukum Mad",
          arabicSample: sample,
          color: const Color(0xFFC492A3), // Muted Dusty Rose
          harakat: "2, 4, atau 6 Harakat",
          description:
              "Panjangkan bacaan sebelum huruf terakhir yang diwaqafkan selama 2, 4, atau 6 harakat secara konsisten.",
          recitationGuide: "",
        );

      case TajweedRule.alifLamSyamsiyah:
        return TajweedInfo(
          rule: rule,
          ruleName: "Alif Lam Syamsiyah",
          category: "Alif Lam",
          arabicSample: sample,
          color: const Color(0xFF8C979E), // Muted Slate Grey
          harakat: "Lam Dilebur",
          description:
              "Abaikan bunyi huruf Lam dan langsung tekan ke huruf bertasydid berikutnya.",
          recitationGuide: "",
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
      AppHaptics.medium();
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
    final textColor = settings.textColor;

    return Material(
      color: isDark ? const Color(0xFF1A1E1B) : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          MediaQuery.of(context).padding.bottom + 28,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle minimalis
            Center(
              child: Container(
                width: 32,
                height: 3.5,
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Baris atas: Potongan Arab besar & bersih sejajar tombol tutup ×
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        info.arabicSample,
                        style: settings.getArabicStyle(
                          fontSize: 36,
                          color: info.color,
                          fontWeight: FontWeight.bold,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (settings.hapticEnabled) {
                      AppHaptics.light();
                    }
                    Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: textColor.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Nama hukum tajwid + label durasi tipis tanpa pil
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  info.ruleName,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  info.harakat,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.5),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Deskripsi super ringkas (1–2 kalimat inti cara membaca)
            Text(
              info.description,
              style: TextStyle(
                color: textColor.withValues(alpha: 0.74),
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Konversi angka Latin ke digit Arab-Indik (٠١٢٣٤٥٦٧٨٩).
String toArabicIndicDigits(int number) {
  const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return number
      .toString()
      .split('')
      .map((d) => arabicDigits[int.parse(d)])
      .join();
}

/// Penanda nomor akhir ayat minimalis berbentuk lingkaran tipis 1px yang konsisten
/// untuk Mode Biasa maupun Mode Mushaf, dengan angka terpusat sempurna.
InlineSpan buildAyahEndMarkerSpan({
  required int ayahNumber,
  required double arabicFontSize,
  required Color accentColor,
  double trailingSpacing = 0,
  bool isMushafMode = false,
}) {
  final digits = toArabicIndicDigits(ayahNumber);
  final digitCount = digits.length;

  final double circleSize = isMushafMode
      ? (arabicFontSize * 1.15).clamp(22.0, 26.0)
      : (arabicFontSize * 0.96).clamp(26.0, 30.0);

  final double digitFontSize = circleSize *
      (digitCount >= 3 ? 0.38 : (digitCount == 2 ? 0.44 : 0.48));

  return WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: EdgeInsetsDirectional.only(
        start: isMushafMode ? 5 : 8,
        end: trailingSpacing,
      ),
      child: Container(
        width: circleSize,
        height: circleSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: accentColor.withValues(alpha: 0.55),
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            digits,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: digitFontSize,
              fontWeight: FontWeight.w600,
              color: accentColor,
              height: 1.0,
            ),
          ),
        ),
      ),
    ),
  );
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
  // In-memory caching for tajweed parsing and TextSpans
  static final Map<String, List<_TajweedMatch>> _cachedMatches = {};
  static final Map<String, List<InlineSpan>> _cachedSpans = {};

  static void clearCache() {
    _cachedMatches.clear();
    _cachedSpans.clear();
  }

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

    // Check span cache for non-interactive rendering (e.g. Mushaf mode)
    final cacheKey = context == null
        ? "${arabicText}_${baseStyle.fontSize}_${baseStyle.color?.value}_${baseStyle.fontFamily}"
        : null;

    if (cacheKey != null && _cachedSpans.containsKey(cacheKey)) {
      return _cachedSpans[cacheKey]!;
    }

    // Matches with in-memory caching
    List<_TajweedMatch> matches = _cachedMatches[arabicText] ?? [];
    if (!_cachedMatches.containsKey(arabicText)) {
      matches = _findMatches(arabicText);
      if (_cachedMatches.length > 2500) {
        _cachedMatches.clear();
      }
      _cachedMatches[arabicText] = matches;
    }

    if (matches.isEmpty) {
      final res = [TextSpan(text: arabicText, style: baseStyle)];
      if (cacheKey != null) _cachedSpans[cacheKey] = res;
      return res;
    }

    // Sort and resolve overlaps
    final sortedMatches = List<_TajweedMatch>.from(matches);
    sortedMatches.sort((a, b) => a.start.compareTo(b.start));

    final spans = <InlineSpan>[];
    int cursor = 0;

    for (final m in sortedMatches) {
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

    if (cacheKey != null) {
      if (_cachedSpans.length > 3000) {
        _cachedSpans.clear();
      }
      _cachedSpans[cacheKey] = spans;
    }

    return spans;
  }

  /// Helper: Check if index is the beginning of Lafaz Jalalah (Allah / Lillahi)
  static int _findEndOfLafazAllah(String text, int start) {
    final length = text.length;
    int idx = start;
    if (idx < length && (text[idx] == 'ٱ' || text[idx] == 'ا')) {
      idx++;
    }
    // Must have first Lam
    if (idx >= length || text[idx] != 'ل') return -1;
    idx++;
    // Skip diacritics on first Lam
    while (idx < length && _isDiacritic(text.codeUnitAt(idx))) {
      idx++;
    }
    // Must have second Lam
    if (idx >= length || text[idx] != 'ل') return -1;
    idx++;
    // Must have Shaddah or diacritics
    while (idx < length && _isDiacritic(text.codeUnitAt(idx))) {
      idx++;
    }
    // Must have Ha / Ta Marbutah
    if (idx >= length || (text[idx] != 'ه' && text[idx] != 'ة')) return -1;
    idx++;
    // Include diacritics on Ha
    while (idx < length && _isDiacritic(text.codeUnitAt(idx))) {
      idx++;
    }
    // Check for optional Meem in "Allahumma" (اللَّهُمَّ)
    if (idx < length && text[idx] == 'م') {
      idx++;
      while (idx < length && _isDiacritic(text.codeUnitAt(idx))) {
        idx++;
      }
    }
    return idx;
  }

  /// Ensure mandatory Arabic ligatures (especially Lam-Alif 'لا' and Lafaz Jalalah) are not sliced between spans
  static void _ensureLigaturesIntact(String text, List<_TajweedMatch> matches) {
    final length = text.length;

    for (int m = 0; m < matches.length; m++) {
      final match = matches[m];
      int start = match.start;
      int end = match.end;

      // 1. Prevent splitting Lam-Alif (لا) at start boundary
      if (start > 0 && start < length) {
        final ch = text[start];
        if (ch == 'ا' || ch == 'أ' || ch == 'إ' || ch == 'آ' || ch == 'ٱ') {
          int prev = start - 1;
          while (prev >= 0 && _isDiacritic(text.codeUnitAt(prev))) {
            prev--;
          }
          if (prev >= 0 && text[prev] == 'ل') {
            start = prev; // Pull start back to include Lam
          }
        }
      }

      // 2. Prevent splitting Lam-Alif (لا) at end boundary
      if (end > 0 && end < length) {
        int prev = end - 1;
        while (prev >= 0 && _isDiacritic(text.codeUnitAt(prev))) {
          prev--;
        }
        if (prev >= 0 && text[prev] == 'ل') {
          int next = end;
          while (next < length && _isDiacritic(text.codeUnitAt(next))) {
            next++;
          }
          if (next < length) {
            final nextCh = text[next];
            if (nextCh == 'ا' || nextCh == 'أ' || nextCh == 'إ' || nextCh == 'آ' || nextCh == 'ٱ') {
              end = next + 1;
              while (end < length && _isDiacritic(text.codeUnitAt(end))) {
                end++;
              }
            }
          }
        }
      }

      // 3. Prevent slicing inside Lafaz Jalalah (Allah, Lillahi, Allahumma)
      for (int k = 0; k < length; k++) {
        if (text[k] == 'ا' || text[k] == 'ٱ' || text[k] == 'ل') {
          final lEnd = _findEndOfLafazAllah(text, k);
          if (lEnd != -1) {
            if (start > k && start < lEnd) {
              start = k;
            }
            if (end > k && end < lEnd) {
              end = lEnd;
            }
            k = lEnd - 1;
          }
        }
      }

      if (start != match.start || end != match.end) {
        matches[m] = _TajweedMatch(
          start: start,
          end: end,
          rule: match.rule,
          sample: text.substring(start, end),
        );
      }
    }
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
      // 1. ALIF LAM SYAMSIYAH (WITH LAFAZ JALALAH LIGATURE PRESERVATION)
      // ───────────────────────────────────────────────────────────────────────
      if ((ch == 'ا' || ch == 'أ' || ch == 'ٱ') && i + 1 < length && text[i + 1] == 'ل') {
        // Check if this Alif-Lam is part of Lafaz Jalalah (Allah)
        final lafazEnd = _findEndOfLafazAllah(text, i);
        if (lafazEnd != -1) {
          // Highlight entire Lafaz Jalalah as a single unified token without breaking its ligature
          matches.add(_TajweedMatch(
            start: i,
            end: lafazEnd,
            rule: TajweedRule.alifLamSyamsiyah,
            sample: text.substring(i, lafazEnd),
          ));
          i = lafazEnd - 1;
          continue;
        }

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

      // Check if word is Lillahi (لِلّٰهِ) without initial Alif
      if (ch == 'ل') {
        final lafazEnd = _findEndOfLafazAllah(text, i);
        if (lafazEnd != -1) {
          matches.add(_TajweedMatch(
            start: i,
            end: lafazEnd,
            rule: TajweedRule.alifLamSyamsiyah,
            sample: text.substring(i, lafazEnd),
          ));
          i = lafazEnd - 1;
          continue;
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

    _ensureLigaturesIntact(text, matches);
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

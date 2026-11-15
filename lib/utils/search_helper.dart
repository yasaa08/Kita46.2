/// Helper utility for intelligent, normalized, and fuzzy search across
/// Quran Surahs, Doa, Sholat Sunnah, PR 13, and app features.
class SearchHelper {
  /// Arabic diacritics / harakat regex
  static final RegExp _arabicDiacritics = RegExp(
    r'[\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]',
  );

  /// Punctuation and separation characters
  static final RegExp _punctuation = RegExp(r"['’`‘ʻ\-_.,/\\()\[\]{}!?:;*~]");

  /// Multiple whitespace collapse
  static final RegExp _multiSpace = RegExp(r'\s+');

  /// Normalizes a text string for flexible matching.
  /// Converts to lowercase, strips apostrophes/hyphens/punctuation,
  /// and normalizes Indonesian transliteration variants (e.g., sh/sy, q/k, kh/h, dz/z, o/a, aw/au, ay/ai).
  static String normalize(String text) {
    if (text.isEmpty) return '';

    String t = text.toLowerCase();

    // 1. Remove arabic diacritics if any
    t = t.replaceAll(_arabicDiacritics, '');

    // 2. Normalize specific Quran surah aliases & common endings
    // kahfi -> kahf
    t = t.replaceAll(RegExp(r'\bkahfi\b'), 'kahf');
    t = t.replaceAll(RegExp(r'\bal-?kahfi\b'), 'alkahf');

    // 3. Replace punctuation with space
    t = t.replaceAll(_punctuation, ' ');

    // 4. Common Indonesian-Arabic transliteration mappings & diphthongs
    // aw -> au, ay -> ai
    t = t.replaceAll('aw', 'au');
    t = t.replaceAll('ay', 'ai');
    // sh -> sy
    t = t.replaceAll('sh', 'sy');
    // th / ts -> t / s
    t = t.replaceAll('ts', 's');
    t = t.replaceAll('th', 't');
    // dz / dh -> z / d
    t = t.replaceAll('dz', 'z');
    t = t.replaceAll('dh', 'd');
    // kh -> h, gh -> g
    t = t.replaceAll('kh', 'h');
    t = t.replaceAll('gh', 'g');
    // q -> k
    t = t.replaceAll('q', 'k');
    // ee -> i, oo -> u
    t = t.replaceAll('ee', 'i');
    t = t.replaceAll('oo', 'u');
    // o -> a (e.g. baqoroh -> baqarah, sholat -> syalat)
    t = t.replaceAll('o', 'a');

    // 5. Squeeze repeated duplicate letters (e.g. annas -> anas, attaubah -> ataubah)
    final buffer = StringBuffer();
    for (int i = 0; i < t.length; i++) {
      if (i == 0 || t[i] != t[i - 1] || t[i] == ' ') {
        buffer.write(t[i]);
      }
    }
    t = buffer.toString();

    // 6. Clean spaces
    t = t.replaceAll(_multiSpace, ' ').trim();
    return t;
  }

  /// Strips common Arabic article prefixes (al-, an-, at-, as-, ar-, az-, ad-, asy-, etc.)
  static String stripPrefix(String text) {
    String t = text.trim();
    // Strip from raw or normalized string
    t = t.replaceFirst(
      RegExp(r'^(a[lntszrdy]?\s+|al\s*|an\s*|at\s*|as\s*|ar\s*|az\s*|ad\s*|asy\s*|ash\s*)', caseSensitive: false),
      '',
    );
    return t.trim();
  }

  /// Compact alphanumeric string (no spaces, no punctuation)
  static String toCompact(String text) {
    return text.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// Checks if a search query matches a Surah (by number or name).
  static bool matchesSurah(
    String query, {
    required int surahNumber,
    required String surahName,
  }) {
    final qRaw = query.trim().toLowerCase();
    if (qRaw.isEmpty) return true;

    // 1. Direct check on surah number or "surat 18", "surah 18", "qs 18", "18"
    final numMatch = RegExp(r'^(?:surah|surat|qs|no)?\s*(\d+)$', caseSensitive: false).firstMatch(qRaw);
    if (numMatch != null) {
      final parsedNum = int.tryParse(numMatch.group(1) ?? '');
      if (parsedNum == surahNumber) return true;
    }
    if (qRaw == surahNumber.toString()) return true;

    // 2. Direct simple raw substring check
    final sRaw = surahName.toLowerCase();
    if (sRaw.contains(qRaw) || surahNumber.toString().contains(qRaw)) {
      return true;
    }

    // 3. Normalized matching
    final qNorm = normalize(qRaw);
    final sNorm = normalize(surahName);

    if (qNorm.isNotEmpty && sNorm.contains(qNorm)) return true;

    // 4. Stripped prefix matching (e.g. "kahfi" / "kahf" matches "al-kahf")
    final qStripped = stripPrefix(qNorm);
    final sStripped = stripPrefix(sNorm);

    if (qStripped.isNotEmpty && (sStripped.contains(qStripped) || sNorm.contains(qStripped))) {
      return true;
    }

    // 5. Compact matching (ignoring all spaces/hyphens)
    // e.g. "alkahfi" -> "alkahf" matches "al-kahf"
    final qCompact = toCompact(qNorm);
    final sCompact = toCompact(sNorm);
    final qStrippedCompact = toCompact(qStripped);
    final sStrippedCompact = toCompact(sStripped);

    if (qCompact.isNotEmpty) {
      if (sCompact.contains(qCompact) || sStrippedCompact.contains(qCompact)) {
        return true;
      }
    }

    if (qStrippedCompact.isNotEmpty) {
      if (sCompact.contains(qStrippedCompact) || sStrippedCompact.contains(qStrippedCompact)) {
        return true;
      }

      // 6. Prefix & Suffix tolerance (e.g. "kahfi" vs "kahf", "taubat" vs "taubah", "fatih" vs "fatihah")
      if (qStrippedCompact.length >= 3 && sStrippedCompact.length >= 3) {
        if (sStrippedCompact.startsWith(qStrippedCompact) || qStrippedCompact.startsWith(sStrippedCompact)) {
          return true;
        }
      }
    }

    // 7. Multi-word query (all words in query must match)
    final words = qNorm.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length > 1) {
      final allWordsMatch = words.every((word) {
        final wStripped = stripPrefix(word);
        return sNorm.contains(word) ||
            sStripped.contains(wStripped) ||
            sCompact.contains(toCompact(word));
      });
      if (allWordsMatch) return true;
    }

    return false;
  }

  /// General item matcher for items like Doa, Sholat Sunnah, PR 13, Asmaul Husna, Menu.
  static bool matchesGeneral(
    String query, {
    required String title,
    String? searchKey,
    String? subtitle,
    String? category,
    Map<String, dynamic>? data,
  }) {
    final qRaw = query.trim().toLowerCase();
    if (qRaw.isEmpty) return true;

    // Direct check
    final tRaw = title.toLowerCase();
    final kRaw = (searchKey ?? '').toLowerCase();
    final subRaw = (subtitle ?? '').toLowerCase();
    final catRaw = (category ?? '').toLowerCase();

    if (tRaw.contains(qRaw) || kRaw.contains(qRaw) || subRaw.contains(qRaw) || catRaw.contains(qRaw)) {
      return true;
    }

    // If item is a Surah, delegate to matchesSurah
    if (data != null && data['number'] != null && (data['name'] != null || data['name_latin'] != null)) {
      final surahNum = int.tryParse(data['number'].toString()) ?? 0;
      final surahName = (data['name_latin'] ?? data['name'] ?? title).toString();
      if (matchesSurah(query, surahNumber: surahNum, surahName: surahName)) {
        return true;
      }
    }

    // Normalized matching
    final qNorm = normalize(qRaw);
    final tNorm = normalize(tRaw);
    final kNorm = normalize(kRaw);
    final subNorm = normalize(subRaw);

    if (qNorm.isNotEmpty) {
      if (tNorm.contains(qNorm) || kNorm.contains(qNorm) || subNorm.contains(qNorm)) {
        return true;
      }

      final qCompact = toCompact(qNorm);
      final tCompact = toCompact(tNorm);
      final kCompact = toCompact(kNorm);

      if (qCompact.isNotEmpty) {
        if (tCompact.contains(qCompact) || kCompact.contains(qCompact)) {
          return true;
        }
      }

      // Multi-word matching
      final words = qNorm.split(' ').where((w) => w.isNotEmpty).toList();
      if (words.length > 1) {
        final combined = '$tNorm $kNorm $subNorm $tCompact $kCompact';
        final allWordsMatch = words.every((word) => combined.contains(word) || combined.contains(toCompact(word)));
        if (allWordsMatch) return true;
      }
    }

    return false;
  }
}

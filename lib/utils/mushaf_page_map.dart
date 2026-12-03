/// Pemetaan halaman standar Mushaf Madinah (604 halaman, Hafs 'an Asim)
/// lengkap dengan dukungan multi-surah dalam satu halaman (mis. Hal. 601–604).
library;

class MushafPageSegmentSpec {
  final int surahNumber;
  final int startAyah;
  final int endAyah;
  final bool startsSurah;
  final bool endsSurah;

  const MushafPageSegmentSpec({
    required this.surahNumber,
    required this.startAyah,
    required this.endAyah,
    required this.startsSurah,
    required this.endsSurah,
  });
}

/// Jumlah total halaman Mushaf Madinah standar.
const int kTotalMadinahPages = 604;

/// Nomor halaman awal (1–604) untuk setiap surah (indeks 0 = Surah 1 Al-Fatihah).
const List<int> kSurahStartPage = [
  1, // 1. Al-Fatihah
  2, // 2. Al-Baqarah
  50, // 3. Ali 'Imran
  77, // 4. An-Nisa'
  106, // 5. Al-Ma'idah
  128, // 6. Al-An'am
  151, // 7. Al-A'raf
  177, // 8. Al-Anfal
  187, // 9. At-Taubah
  208, // 10. Yunus
  221, // 11. Hud
  235, // 12. Yusuf
  249, // 13. Ar-Ra'd
  255, // 14. Ibrahim
  262, // 15. Al-Hijr
  267, // 16. An-Nahl
  282, // 17. Al-Isra'
  293, // 18. Al-Kahf
  305, // 19. Maryam
  312, // 20. Taha
  322, // 21. Al-Anbiya'
  332, // 22. Al-Hajj
  342, // 23. Al-Mu'minun
  350, // 24. An-Nur
  359, // 25. Al-Furqan
  367, // 26. Asy-Syu'ara'
  377, // 27. An-Naml
  385, // 28. Al-Qasas
  396, // 29. Al-'Ankabut
  404, // 30. Ar-Rum
  411, // 31. Luqman
  415, // 32. As-Sajdah
  418, // 33. Al-Ahzab
  428, // 34. Saba'
  434, // 35. Fatir
  440, // 36. Ya-Sin
  446, // 37. As-Saffat
  453, // 38. Sad
  458, // 39. Az-Zumar
  467, // 40. Ghafir
  477, // 41. Fussilat
  483, // 42. Asy-Syura
  489, // 43. Az-Zukhruf
  496, // 44. Ad-Dukhan
  499, // 45. Al-Jasiyah
  502, // 46. Al-Ahqaf
  507, // 47. Muhammad
  511, // 48. Al-Fath
  515, // 49. Al-Hujurat
  518, // 50. Qaf
  520, // 51. Az-Zariyat
  523, // 52. At-Tur
  526, // 53. An-Najm
  528, // 54. Al-Qamar
  531, // 55. Ar-Rahman
  534, // 56. Al-Waqi'ah
  537, // 57. Al-Hadid
  542, // 58. Al-Mujadalah
  545, // 59. Al-Hasyr
  549, // 60. Al-Mumtahanah
  551, // 61. As-Saff
  553, // 62. Al-Jumu'ah
  554, // 63. Al-Munafiqun
  556, // 64. At-Tagabun
  558, // 65. At-Talaq
  560, // 66. At-Tahrim
  562, // 67. Al-Mulk
  564, // 68. Al-Qalam
  566, // 69. Al-Haqqah
  568, // 70. Al-Ma'arij
  570, // 71. Nuh
  572, // 72. Al-Jinn
  574, // 73. Al-Muzzammil
  575, // 74. Al-Muddassir
  577, // 75. Al-Qiyamah
  578, // 76. Al-Insan
  580, // 77. Al-Mursalat
  582, // 78. An-Naba'
  583, // 79. An-Nazi'at
  585, // 80. 'Abasa
  586, // 81. At-Takwir
  587, // 82. Al-Infitar
  587, // 83. Al-Mutaffifin
  589, // 84. Al-Insyiqaq
  590, // 85. Al-Buruj
  591, // 86. At-Tariq
  591, // 87. Al-A'la
  592, // 88. Al-Gasyiyah
  593, // 89. Al-Fajr
  594, // 90. Al-Balad
  595, // 91. Asy-Syams
  595, // 92. Al-Lail
  596, // 93. Ad-Duha
  596, // 94. Asy-Syarh
  597, // 95. At-Tin
  597, // 96. Al-'Alaq
  598, // 97. Al-Qadr
  598, // 98. Al-Bayyinah
  599, // 99. Az-Zalzalah
  599, // 100. Al-'Adiyat
  600, // 101. Al-Qari'ah
  600, // 102. At-Takasur
  601, // 103. Al-'Asr
  601, // 104. Al-Humazah
  601, // 105. Al-Fil
  602, // 106. Quraisy
  602, // 107. Al-Ma'un
  602, // 108. Al-Kausar
  603, // 109. Al-Kafirun
  603, // 110. An-Nasr
  603, // 111. Al-Lahab
  604, // 112. Al-Ikhlas
  604, // 113. Al-Falaq
  604, // 114. An-Nas
];

/// Jumlah ayat tiap surah (indeks 0 = Surah 1).
const List<int> kSurahAyahCount = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109,
  123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
  60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
  28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
  15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
  5, 4, 5, 6,
];

/// Batas awal tiap Juz [halaman, surah, ayat] pada Mushaf Madinah 604 halaman.
const List<List<int>> kJuzStartBoundaries = [
  [1, 1, 1], // Juz 1
  [22, 2, 142], // Juz 2
  [42, 2, 253], // Juz 3
  [62, 3, 93], // Juz 4
  [82, 4, 24], // Juz 5
  [102, 4, 148], // Juz 6
  [121, 5, 82], // Juz 7
  [142, 6, 111], // Juz 8
  [162, 7, 88], // Juz 9
  [182, 8, 41], // Juz 10
  [201, 9, 93], // Juz 11
  [222, 11, 6], // Juz 12
  [242, 12, 53], // Juz 13
  [262, 15, 1], // Juz 14
  [282, 17, 1], // Juz 15
  [302, 18, 75], // Juz 16
  [322, 21, 1], // Juz 17
  [342, 23, 1], // Juz 18
  [362, 25, 21], // Juz 19
  [382, 27, 56], // Juz 20
  [402, 29, 46], // Juz 21
  [422, 33, 31], // Juz 22
  [442, 36, 28], // Juz 23
  [462, 39, 32], // Juz 24
  [482, 41, 47], // Juz 25
  [502, 46, 1], // Juz 26
  [522, 51, 31], // Juz 27
  [542, 58, 1], // Juz 28
  [562, 67, 1], // Juz 29
  [582, 78, 1], // Juz 30
];

/// Pemetaan eksak halaman pembuka dan halaman multi-surah (termasuk Juz 30).
/// Format: pageNumber -> list of [surahNumber, startAyah, endAyah].
const Map<int, List<List<int>>> kExactMadinahPages = {
  1: [
    [1, 1, 7],
  ],
  2: [
    [2, 1, 5],
  ],
  582: [
    [78, 1, 40],
  ],
  585: [
    [80, 1, 42],
  ],
  586: [
    [81, 1, 29],
  ],
  587: [
    [82, 1, 19],
    [83, 1, 6],
  ],
  588: [
    [83, 7, 36],
  ],
  589: [
    [84, 1, 25],
  ],
  590: [
    [85, 1, 22],
  ],
  591: [
    [86, 1, 17],
    [87, 1, 19],
  ],
  592: [
    [88, 1, 26],
  ],
  593: [
    [89, 1, 30],
  ],
  594: [
    [90, 1, 20],
  ],
  595: [
    [91, 1, 15],
    [92, 1, 21],
  ],
  596: [
    [93, 1, 11],
    [94, 1, 8],
  ],
  597: [
    [95, 1, 8],
    [96, 1, 19],
  ],
  598: [
    [97, 1, 5],
    [98, 1, 8],
  ],
  599: [
    [99, 1, 8],
    [100, 1, 11],
  ],
  600: [
    [101, 1, 11],
    [102, 1, 8],
  ],
  601: [
    [103, 1, 3],
    [104, 1, 9],
    [105, 1, 5],
  ],
  602: [
    [106, 1, 4],
    [107, 1, 7],
    [108, 1, 3],
  ],
  603: [
    [109, 1, 6],
    [110, 1, 3],
    [111, 1, 5],
  ],
  604: [
    [112, 1, 4],
    [113, 1, 5],
    [114, 1, 6],
  ],
};

int getMadinahStartPageForSurah(int surahNumber) {
  final idx = (surahNumber - 1).clamp(0, kSurahStartPage.length - 1);
  return kSurahStartPage[idx];
}

int getJuzForMadinahPage(int pageNumber) {
  int juz = 1;
  for (int i = 0; i < kJuzStartBoundaries.length; i++) {
    if (pageNumber >= kJuzStartBoundaries[i][0]) {
      juz = i + 1;
    } else {
      break;
    }
  }
  return juz;
}

/// Mengembalikan daftar nomor surah yang perlu dimuat untuk merender [pageNumber].
List<int> getSurahNumbersForMadinahPage(int pageNumber) {
  final exact = kExactMadinahPages[pageNumber];
  if (exact != null) {
    return exact.map((e) => e[0]).toList();
  }

  final List<int> surahs = [];
  for (int s = 1; s <= 114; s++) {
    final startP = kSurahStartPage[s - 1];
    final nextStartP = s < 114 ? kSurahStartPage[s] : kTotalMadinahPages + 1;
    final endP = nextStartP > startP ? nextStartP - 1 : startP;
    if (pageNumber >= startP && pageNumber <= endP) {
      surahs.add(s);
    }
  }
  if (surahs.isEmpty) return [1];
  return surahs;
}

/// Menghitung rentang ayat per surah pada halaman Madinah [pageNumber].
/// Memanfaatkan titik jangkar Juz dan distribusi bobot panjang ayat agar setiap
/// halaman terisi penuh dan seimbang.
List<MushafPageSegmentSpec> buildMadinahPageSegments(
  int pageNumber,
  Map<int, Map<String, dynamic>> surahJsonCache,
) {
  final exact = kExactMadinahPages[pageNumber];
  if (exact != null) {
    return exact.map((seg) {
      final s = seg[0];
      final startA = seg[1];
      final endA = seg[2];
      final totalA = kSurahAyahCount[s - 1];
      return MushafPageSegmentSpec(
        surahNumber: s,
        startAyah: startA,
        endAyah: endA,
        startsSurah: startA == 1,
        endsSurah: endA >= totalA,
      );
    }).toList();
  }

  final surahs = getSurahNumbersForMadinahPage(pageNumber);
  final List<MushafPageSegmentSpec> specs = [];

  for (final s in surahs) {
    final totalAyahs = kSurahAyahCount[s - 1];
    final startP = kSurahStartPage[s - 1];
    final nextStartP = s < 114 ? kSurahStartPage[s] : kTotalMadinahPages + 1;
    final endP = nextStartP > startP ? nextStartP - 1 : startP;

    if (startP == endP) {
      specs.add(MushafPageSegmentSpec(
        surahNumber: s,
        startAyah: 1,
        endAyah: totalAyahs,
        startsSurah: true,
        endsSurah: true,
      ));
      continue;
    }

    // Kumpulkan jangkar (page -> startAyah) di dalam surah ini.
    // Khusus Al-Baqarah, halaman 2 sudah dipetakan eksak (1..5), sehingga
    // sisa surah dimulai pada halaman 3 dari ayat 6.
    final int bodyStartPage = s == 2 ? 3 : startP;
    final int bodyStartAyah = s == 2 ? 6 : 1;

    final List<List<int>> anchors = [
      [bodyStartPage, bodyStartAyah],
    ];

    for (final juz in kJuzStartBoundaries) {
      final jp = juz[0];
      final js = juz[1];
      final ja = juz[2];
      if (js == s && jp > bodyStartPage && jp <= endP && ja > bodyStartAyah) {
        anchors.add([jp, ja]);
      }
    }
    anchors.add([endP + 1, totalAyahs + 1]);

    // Temukan segmen jangkar yang melingkupi pageNumber
    int segStartPage = bodyStartPage;
    int segEndPage = endP;
    int segStartAyah = bodyStartAyah;
    int segEndAyah = totalAyahs;

    for (int i = 0; i < anchors.length - 1; i++) {
      final aPage = anchors[i][0];
      final bPage = anchors[i + 1][0];
      if (pageNumber >= aPage && pageNumber < bPage) {
        segStartPage = aPage;
        segEndPage = bPage - 1;
        segStartAyah = anchors[i][1];
        segEndAyah = (anchors[i + 1][1] - 1).clamp(segStartAyah, totalAyahs);
        break;
      }
    }

    final int pageSpan = (segEndPage - segStartPage + 1).clamp(1, 100);
    if (pageSpan == 1) {
      specs.add(MushafPageSegmentSpec(
        surahNumber: s,
        startAyah: segStartAyah,
        endAyah: segEndAyah,
        startsSurah: segStartAyah == 1,
        endsSurah: segEndAyah >= totalAyahs,
      ));
      continue;
    }

    // Distribusikan ayat dalam rentang [segStartAyah..segEndAyah] ke pageSpan halaman
    // secara proporsional berdasarkan panjang teks Arab masing-masing ayat.
    final Map<String, dynamic> texts =
        (surahJsonCache[s]?['text'] as Map<String, dynamic>?) ?? const {};
    final List<int> weights = [];
    int totalWeight = 0;
    for (int a = segStartAyah; a <= segEndAyah; a++) {
      final len = (texts[a.toString()]?.toString().length ?? 40) + 12;
      weights.add(len);
      totalWeight += len;
    }

    final int pageOffset = (pageNumber - segStartPage).clamp(0, pageSpan - 1);
    final double targetStartW = (totalWeight * pageOffset) / pageSpan;
    final double targetEndW = (totalWeight * (pageOffset + 1)) / pageSpan;

    int ayahIdxForWeight(double target) {
      int acc = 0;
      for (int i = 0; i < weights.length; i++) {
        if (acc + weights[i] * 0.5 >= target) {
          return i;
        }
        acc += weights[i];
      }
      return weights.length;
    }

    int relStart = pageOffset == 0 ? 0 : ayahIdxForWeight(targetStartW);
    int relEndExclusive = pageOffset == pageSpan - 1
        ? weights.length
        : ayahIdxForWeight(targetEndW);

    if (relStart >= weights.length) relStart = weights.length - 1;
    if (relEndExclusive <= relStart) {
      relEndExclusive = (relStart + 1).clamp(1, weights.length);
    }

    final int startAyah = segStartAyah + relStart;
    final int endAyah = segStartAyah + relEndExclusive - 1;

    specs.add(MushafPageSegmentSpec(
      surahNumber: s,
      startAyah: startAyah,
      endAyah: endAyah,
      startsSurah: startAyah == 1,
      endsSurah: endAyah >= totalAyahs,
    ));
  }

  return specs;
}

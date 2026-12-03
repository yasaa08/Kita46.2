import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/app_settings.dart';
import 'package:kita_46_2/mushaf_page_view.dart';
import 'package:kita_46_2/utils/quran_text_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('QuranTransliterator Sanitization & Latin Tests', () {
    test('cleanTransliteration removes HTML tags, entities, and control/replacement chars', () {
      expect(
        QuranTransliterator.cleanTransliteration(
          '<u>b</u>ismi llāhi r-raḥ\uFFFCmāni r-raḥ\uFFFDī<i>mi</i>',
        ),
        'bismi llāhi r-raḥmāni r-raḥīmi',
      );

      expect(
        QuranTransliterator.cleanTransliteration(
          'al-&apos;ālamīna &#39;alā\u0007\u001F\u0085 ṣirāṭ',
        ),
        "al-'ālamīna 'alā ṣirāṭ",
      );

      expect(
        QuranTransliterator.cleanTransliteration('<u>A</u>l-ḥamdu\u0652 lillāh'),
        'Al-ḥamdu lillāh',
      );
    });

    test('toLatin produces clean output without Arabic diacritics or replacement chars', () {
      const samples = [
        'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
        'اَلْحَمْدُ لِلّٰهِ رَبِّ الْعٰلَمِيْنَۙ',
        'اِيَّاكَ نَعْبُدُ وَاِيَّاكَ نَسْتَعِيْنُۗ',
        'صِرَاطَ الَّذِيْنَ اَنْعَمْتَ عَلَيْهِمْ ەۙ غَيْرِ الْمَغْضُوْبِ عَلَيْهِمْ وَلَا الضَّاۤلِّيْنَ ࣖ',
        'الَّذِيْنَ يُؤْمِنُوْنَ بِالْغَيْبِ',
      ];

      final forbidden = RegExp(
        r'[\u0000-\u001F\u007F-\u009F\uFFFD\uFFFC\u0600-\u06FF\u08A0-\u08FF]',
      );

      for (final s in samples) {
        final latin = QuranTransliterator.toLatin(s);
        expect(latin, isNotEmpty);
        expect(forbidden.hasMatch(latin), isFalse, reason: 'Broken char in: $latin');
      }

      expect(
        QuranTransliterator.toLatin('اِيَّاكَ نَعْبُدُ'),
        'iyyāka na\'budu',
      );
      expect(
        QuranTransliterator.toLatin('الَّذِيْنَ'),
        'alladzīna',
      );
    });
  });

  group('Indonesian Surah Name & Alias Search Tests', () {
    test('getIndonesianSurahName normalizes Kemenag RI standard names', () {
      expect(getIndonesianSurahName(3, "Ali 'Imran"), "Ali 'Imran");
      expect(getIndonesianSurahName(17, "Al-Isra'"), "Al-Isra'");
      expect(getIndonesianSurahName(40, 'Gafir'), "Al-Mu'min");
      expect(getIndonesianSurahName(40, 'Ghafir'), "Al-Mu'min");
      expect(getIndonesianSurahName(41, 'Fussilat'), 'Fussilat');
      expect(getIndonesianSurahName(64, 'At-Tagabun'), 'At-Taghabun');
      expect(getIndonesianSurahName(68, 'Al-Qalam'), 'Al-Qalam');
      expect(getIndonesianSurahName(69, 'Al-Haqqah'), 'Al-Haqqah');
      expect(getIndonesianSurahName(76, 'Al-Insan'), 'Al-Insan');
      expect(getIndonesianSurahName(87, "Al-A'la"), "Al-A'la");
      expect(getIndonesianSurahName(111, 'Al-Masad'), 'Al-Lahab');

      // Asy-syamsiyah checks
      expect(getIndonesianSurahName(4, ''), "An-Nisa'");
      expect(getIndonesianSurahName(9, ''), 'At-Taubah');
      expect(getIndonesianSurahName(13, ''), "Ar-Ra'd");
      expect(getIndonesianSurahName(26, ''), "Asy-Syu'ara'");
      expect(getIndonesianSurahName(44, ''), 'Ad-Dukhan');
      expect(getIndonesianSurahName(78, ''), "An-Naba'");
      expect(getIndonesianSurahName(81, ''), 'At-Takwir');
      expect(getIndonesianSurahName(91, ''), 'Asy-Syams');
      expect(getIndonesianSurahName(93, 'Ad-Duha'), 'Ad-Dhuha');
      expect(getIndonesianSurahName(95, ''), 'At-Tin');
      expect(getIndonesianSurahName(110, ''), 'An-Nasr');
      expect(getIndonesianSurahName(114, ''), 'An-Nas');
    });

    test('matchesSurahQuery matches flexible spelling and popular aliases', () {
      // Flexible spelling
      expect(matchesSurahQuery(69, 'Al-Haqqah', 'al haqoh'), isTrue);
      expect(matchesSurahQuery(69, 'Al-Haqqah', 'al haqah'), isTrue);
      expect(matchesSurahQuery(64, 'At-Tagabun', 'at tagabun'), isTrue);
      expect(matchesSurahQuery(64, 'At-Tagabun', 'at taghabun'), isTrue);
      expect(matchesSurahQuery(3, "Ali 'Imran", 'al imran'), isTrue);
      expect(matchesSurahQuery(56, "Al-Waqi'ah", 'al waqiah'), isTrue);
      expect(matchesSurahQuery(18, 'Al-Kahf', 'al kahfi'), isTrue);
      expect(matchesSurahQuery(36, 'Ya-Sin', 'yasin'), isTrue);

      // Popular aliases
      expect(matchesSurahQuery(17, "Al-Isra'", 'bani israil'), isTrue);
      expect(matchesSurahQuery(17, "Al-Isra'", 'isra'), isTrue);
      expect(matchesSurahQuery(40, 'Gafir', 'ghafir'), isTrue);
      expect(matchesSurahQuery(40, 'Gafir', 'gafir'), isTrue);
      expect(matchesSurahQuery(40, 'Gafir', "al-mu'min"), isTrue);
      expect(matchesSurahQuery(40, 'Gafir', 'mukmin'), isTrue);
      expect(matchesSurahQuery(68, 'Al-Qalam', 'nun'), isTrue);
      expect(matchesSurahQuery(68, 'Al-Qalam', 'qalam'), isTrue);
      expect(matchesSurahQuery(76, 'Al-Insan', 'ad-dahr'), isTrue);
      expect(matchesSurahQuery(76, 'Al-Insan', 'dahr'), isTrue);
      expect(matchesSurahQuery(76, 'Al-Insan', 'insan'), isTrue);
      expect(matchesSurahQuery(111, 'Al-Masad', 'al-masad'), isTrue);
      expect(matchesSurahQuery(111, 'Al-Masad', 'masad'), isTrue);
      expect(matchesSurahQuery(111, 'Al-Masad', 'lahab'), isTrue);
      expect(matchesSurahQuery(111, 'Al-Masad', 'al-lahab'), isTrue);
    });
  });

  group('MushafPageView Immersive Full-Page Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear();
    });

    testWidgets('renders full-bleed mushaf with hidden controls by default and tap-to-toggle',
        (tester) async {
      await AppSettings.instance.loadSettings();

      await tester.pumpWidget(
        const MaterialApp(
          home: MushafPageView(
            surahNumber: 112,
            surahName: 'Al-Ikhlas',
            revelation: 'Makkiyah',
          ),
        ),
      );

      // Wait for async asset JSON loading
      await tester.pumpAndSettle();

      // Header metadata: Juz 30 on left, Hal. 1 in center, Al-Ikhlas on right
      expect(find.text('Juz 30'), findsOneWidget);
      expect(find.text('Hal. 1'), findsOneWidget);
      expect(find.text('Al-Ikhlas'), findsWidgets);

      // Classical Surah banner and centered Basmalah
      expect(find.textContaining('سُورَةُ'), findsOneWidget);
      expect(find.text('بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ'), findsOneWidget);

      // No palette or tT icon in AppBar
      expect(find.byIcon(Icons.palette_outlined), findsNothing);
      expect(find.byIcon(Icons.format_size_rounded), findsNothing);

      // PageView has reverse: true
      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView.reverse, isTrue);

      // Inline separated ornate ayah marker (﴿ + ١ + ﴾) present via WidgetSpan
      expect(find.text('\uFD3F'), findsWidgets);
      expect(find.text('١'), findsWidgets);
      expect(find.text('\uFD3E'), findsWidgets);

      // Controls start hidden (AnimatedOpacity = 0.0)
      final opacitiesBefore = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .map((w) => w.opacity)
          .toList();
      expect(opacitiesBefore, everyElement(0.0));

      // Tap center of Mushaf page to toggle controls ON
      await tester.tapAt(tester.getCenter(find.byType(PageView)));
      await tester.pumpAndSettle();

      final opacitiesAfterTap = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .map((w) => w.opacity)
          .toList();
      expect(opacitiesAfterTap, everyElement(1.0));

      // Tap again to hide controls
      await tester.tapAt(tester.getCenter(find.byType(PageView)));
      await tester.pumpAndSettle();

      final opacitiesAfterSecondTap = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .map((w) => w.opacity)
          .toList();
      expect(opacitiesAfterSecondTap, everyElement(0.0));
    });

    testWidgets('does not render Basmalah on Surah At-Taubah (9)', (tester) async {
      await AppSettings.instance.loadSettings();

      await tester.pumpWidget(
        const MaterialApp(
          home: MushafPageView(
            surahNumber: 9,
            surahName: 'At-Taubah',
            revelation: 'Madaniyah',
          ),
        ),
      );
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('سُورَةُ'), findsOneWidget);
      expect(find.text('بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ'), findsNothing);
      expect(find.text('Juz 10'), findsOneWidget);
    });
  });
}

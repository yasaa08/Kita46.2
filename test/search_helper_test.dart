import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/utils/search_helper.dart';

void main() {
  group('SearchHelper Surah Matching Tests', () {
    const alKahf = {'number': 18, 'name': 'Al-Kahf'};
    const alBaqarah = {'number': 2, 'name': 'Al-Baqarah'};
    const aliImran = {'number': 3, 'name': "Ali 'Imran"};
    const atTaubah = {'number': 9, 'name': 'At-Taubah'};
    const yaSin = {'number': 36, 'name': 'Ya-Sin'};
    const alWaqiah = {'number': 56, 'name': "Al-Waqi'ah"};
    const anNas = {'number': 114, 'name': 'An-Nas'};
    const alFatihah = {'number': 1, 'name': 'Al-Fatihah'};
    const adDhuha = {'number': 93, 'name': 'Ad-Duha'};
    const alInsyirah = {'number': 94, 'name': 'Al-Insyirah'};

    test('Al-Kahf matches all variations: kahfi, al kahfi, alkahfi, al-kahfi, kahf, al kahf, 18', () {
      final queries = [
        'kahfi',
        'al kahfi',
        'alkahfi',
        'al-kahfi',
        'kahf',
        'al kahf',
        'alkahf',
        'al-kahf',
        '18',
        'surat 18',
        'surah 18',
        'qs 18',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: alKahf['number'] as int,
          surahName: alKahf['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Al-Kahf');
      }
    });

    test('Al-Baqarah matches baqarah, baqoroh, al baqarah, albaqarah, al-baqarah, 2', () {
      final queries = [
        'baqarah',
        'baqoroh',
        'al baqarah',
        'albaqarah',
        'al-baqarah',
        '2',
        'surah 2',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: alBaqarah['number'] as int,
          surahName: alBaqarah['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Al-Baqarah');
      }
    });

    test('Ali Imran matches ali imran, ali-imran, al imran, imran, 3', () {
      final queries = [
        'ali imran',
        'ali-imran',
        'al imran',
        'imran',
        "ali 'imran",
        '3',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: aliImran['number'] as int,
          surahName: aliImran['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Ali Imran');
      }
    });

    test('At-Taubah matches taubah, at taubah, at-taubah, attaubah, tawbah, 9', () {
      final queries = [
        'taubah',
        'at taubah',
        'at-taubah',
        'attaubah',
        'tawbah',
        '9',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: atTaubah['number'] as int,
          surahName: atTaubah['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match At-Taubah');
      }
    });

    test('Ya-Sin matches yasin, ya sin, ya-sin, yaseen, 36', () {
      final queries = [
        'yasin',
        'ya sin',
        'ya-sin',
        'yaseen',
        '36',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: yaSin['number'] as int,
          surahName: yaSin['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Ya-Sin');
      }
    });

    test('Al-Waqiah matches waqiah, al waqiah, al-waqiah, waqi\'ah, 56', () {
      final queries = [
        'waqiah',
        'al waqiah',
        'al-waqiah',
        "al waqi'ah",
        '56',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: alWaqiah['number'] as int,
          surahName: alWaqiah['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Al-Waqiah');
      }
    });

    test('An-Nas matches nas, an nas, an-nas, annas, 114', () {
      final queries = [
        'nas',
        'an nas',
        'an-nas',
        'annas',
        '114',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: anNas['number'] as int,
          surahName: anNas['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match An-Nas');
      }
    });

    test('Al-Fatihah matches fatihah, al fatihah, alfatihah, fatih, 1', () {
      final queries = [
        'fatihah',
        'al fatihah',
        'alfatihah',
        'fatih',
        '1',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: alFatihah['number'] as int,
          surahName: alFatihah['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Al-Fatihah');
      }
    });

    test('Ad-Duha matches duha, dhuha, ad duha, ad dhuha, ad-duha', () {
      final queries = [
        'duha',
        'dhuha',
        'ad duha',
        'ad dhuha',
        'ad-duha',
        '93',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: adDhuha['number'] as int,
          surahName: adDhuha['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Ad-Duha');
      }
    });

    test('Al-Insyirah matches insyirah, inshirah, al insyirah, al inshirah', () {
      final queries = [
        'insyirah',
        'inshirah',
        'al insyirah',
        'al inshirah',
        '94',
      ];

      for (final q in queries) {
        final matches = SearchHelper.matchesSurah(
          q,
          surahNumber: alInsyirah['number'] as int,
          surahName: alInsyirah['name'] as String,
        );
        expect(matches, isTrue, reason: 'Query "$q" should match Al-Insyirah');
      }
    });
  });

  group('SearchHelper General Matching Tests', () {
    test('Matches Doa, Sholat Sunnah, PR 13 with normalized words', () {
      expect(
        SearchHelper.matchesGeneral(
          'perlindungan',
          title: 'Doa Perlindungan Asad',
          searchKey: 'doa perlindungan asad',
        ),
        isTrue,
      );

      expect(
        SearchHelper.matchesGeneral(
          'sholat dhuha',
          title: 'Sholat Dhuha',
          searchKey: 'sholat dhuha',
        ),
        isTrue,
      );

      expect(
        SearchHelper.matchesGeneral(
          'pr 9',
          title: 'PR-9',
          searchKey: 'pr-9',
        ),
        isTrue,
      );

      expect(
        SearchHelper.matchesGeneral(
          'kahfi',
          title: 'Al-Kahf',
          searchKey: 'surah 18 Al-Kahf',
          data: {'number': 18, 'name': 'Al-Kahf'},
        ),
        isTrue,
      );
    });
  });
}

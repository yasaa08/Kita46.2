import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/utils/search_helper.dart';

void main() {
  test('SearchHelper basic unit test', () {
    expect(
      SearchHelper.matchesSurah(
        'kahfi',
        surahNumber: 18,
        surahName: 'Al-Kahf',
      ),
      isTrue,
    );
  });
}

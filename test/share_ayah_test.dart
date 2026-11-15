import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/widgets/share_ayah_sheet.dart';

void main() {
  testWidgets('ShareAyahSheet builds properly with verse content and themes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ShareAyahSheet(
            surahNumber: 8,
            surahName: 'Al-Anfal',
            revelation: 'Madaniyah',
            verseNumber: '30',
            arabText: 'وَاللَّهُ خَيْرُ الْمَاكِرِينَ',
            translationText: 'Dan Allah adalah sebaik-baik pembalas tipu daya.',
          ),
        ),
      ),
    );

    // Verify presence of title & surah badge
    expect(find.text('Bagikan Ayat'), findsOneWidget);
    expect(find.text('Al-Anfal : Ayat 30'), findsOneWidget);
    expect(find.text('(al-anfal 8:30)'), findsOneWidget);
    expect(find.text('Dan Allah adalah sebaik-baik pembalas tipu daya.'), findsOneWidget);
    expect(find.text('KITA 46.2'), findsOneWidget);
    expect(find.text('Bagikan Gambar'), findsOneWidget);
    expect(find.text('Salin Teks'), findsOneWidget);
  });
}

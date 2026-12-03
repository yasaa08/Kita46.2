import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/login_page.dart';
import 'package:kita_46_2/onboarding_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('OnboardingPage Animated Icon Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets(
        'renders 4 animated Material Rounded Icon slides with no Image widgets and completes onboarding',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: OnboardingPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));

      // Pastikan tidak ada Image.asset maupun mockup pada onboarding
      expect(find.byType(Image), findsNothing);

      // Slide 0
      expect(find.text('Al-Qur’an\nNyaman Dibaca'), findsOneWidget);
      expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);

      // Slide 1
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Dengar Tanpa\nKoneksi Internet'), findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);

      // Slide 2
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Ibadah Tenang\nBebas Iklan'), findsOneWidget);
      expect(find.byIcon(Icons.verified_user_rounded), findsOneWidget);

      // Slide 3
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Catatan\nIbadah & Pengajian'), findsOneWidget);
      expect(find.byIcon(Icons.edit_note_rounded), findsOneWidget);
      expect(find.text('Mulai'), findsOneWidget);

      // Selesaikan onboarding
      await tester.tap(find.text('Mulai'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), isTrue);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets(
        'tapping Lewati saves has_seen_onboarding and navigates to LoginPage',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OnboardingPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));

      await tester.tap(find.text('Lewati'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), isTrue);
      expect(find.byType(LoginPage), findsOneWidget);
    });
  });
}

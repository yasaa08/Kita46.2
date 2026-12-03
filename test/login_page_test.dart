import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/login_page.dart';

void main() {
  Widget buildTestApp({AuthMode initialMode = AuthMode.welcome}) {
    return MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: AuthPage(initialMode: initialMode),
    );
  }

  testWidgets('Single-page AuthPage morphs smoothly: welcome -> login -> register -> welcome',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    // ── State 1: Welcome ──────────────────────────────────────────────────
    expect(find.text('Assalamualaikum'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Masuk sebagai Tamu'), findsOneWidget);

    // ── State 2: Login (sheet naik sedang) ────────────────────────────────
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Masuk'), findsNWidgets(2)); // Header panel + tombol utama
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);

    // Toggle password visibility
    final passwordFieldBefore = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Kata Sandi'),
    );
    expect(passwordFieldBefore.obscureText, isTrue);

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pump();

    final passwordFieldAfter = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Kata Sandi'),
    );
    expect(passwordFieldAfter.obscureText, isFalse);

    // ── State 3: Register (sheet naik lebih tinggi) ───────────────────────
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun'), findsNWidgets(2)); // Header panel + tombol
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Nama Depan'), findsOneWidget);
    expect(find.text('Nama Belakang'), findsOneWidget);
    expect(find.text('Daftar dengan Google'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsNothing);

    // ── Kembali ke Welcome via tombol back ────────────────────────────────
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Assalamualaikum'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
  });

  testWidgets('LoginPage compatibility wrapper renders AuthPage cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const LoginPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.text('Assalamualaikum'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/auth_page.dart';
import 'package:kita_46_2/utils/auth_guard.dart';

void main() {
  tearDown(() {
    AuthGuard.debugIsLoggedInOverride = null;
  });

  testWidgets('AuthGuard blocks guest and shows login bottom sheet',
      (WidgetTester tester) async {
    AuthGuard.debugIsLoggedInOverride = false;
    bool? guardResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                guardResult = AuthGuard.requireLogin(context);
              },
              child: const Text('Aksi Terkunci'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aksi Terkunci'));
    await tester.pumpAndSettle();

    expect(guardResult, isFalse);
    expect(find.text('Masuk ke Akun'), findsOneWidget);
    expect(
      find.text(
        'Masuk untuk menyimpan riwayat, bookmark, dan unduhan.',
      ),
      findsOneWidget,
    );
    expect(find.text('Masuk / Daftar'), findsOneWidget);
    expect(find.text('Nanti Saja'), findsOneWidget);

    // Tap "Masuk / Daftar" navigates to AuthPage
    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
  });

  testWidgets('AuthGuard allows logged-in user without showing prompt',
      (WidgetTester tester) async {
    AuthGuard.debugIsLoggedInOverride = true;
    bool? guardResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                guardResult = AuthGuard.requireLogin(context);
              },
              child: const Text('Aksi Terkunci'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aksi Terkunci'));
    await tester.pumpAndSettle();

    expect(guardResult, isTrue);
    expect(find.text('Masuk ke Akun'), findsNothing);
  });
}

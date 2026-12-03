import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/asmaul_husna_page.dart';
import 'package:kita_46_2/murottal_audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AsmaulHusnaPage Grid Typography Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear();
    });

    testWidgets('renders 3-column grid with large LPMQ Arabic text and no overflow on 360dp phone',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: AsmaulHusnaPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GridView), findsOneWidget);

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
      expect(delegate.childAspectRatio, 0.95);

      // Verify Arabic text style uses LPMQ with 26-28sp and height 1.4
      final arabicTexts = tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.style?.fontFamily == 'LPMQ')
          .toList();
      expect(arabicTexts, isNotEmpty);
      expect(arabicTexts.first.style?.fontSize, inInclusiveRange(26.0, 28.0));
      expect(arabicTexts.first.style?.height, 1.4);
      expect(arabicTexts.first.style?.fontWeight, FontWeight.w500);
    });
  });

  group('MurottalAudioService Safe Initialization & Qari Switch Tests', () {
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
        return Directory.systemTemp.path;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
    });

    test('ensureInitialized is idempotent and does not throw LateInitializationError', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final service = MurottalAudioService();
      // Calling ensureInitialized concurrently should safely complete without throwing
      await Future.wait([
        service.ensureInitialized(),
        service.ensureInitialized(),
      ]);
      expect(service.isInitializing, isFalse);
    });

    test('setQari updates selectedQari, persists to SharedPreferences, and changes audio URL', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final service = MurottalAudioService();
      final qariA = MurottalAudioService.availableQaris[0];
      final qariB = MurottalAudioService.availableQaris[1];

      await service.setQari(qariA);
      final urlA = service.getAyahAudioUrl(1, 1);

      await service.setQari(qariB);
      final urlB = service.getAyahAudioUrl(1, 1);

      expect(service.selectedQari.id, qariB.id);
      expect(urlA, contains(qariA.folder));
      expect(urlB, contains(qariB.folder));
      expect(urlA, isNot(equals(urlB)));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('selected_murottal_qari_id'), qariB.id);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/notes_service.dart';
import 'package:kita_46_2/notes_list_page.dart';
import 'package:kita_46_2/note_editor_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('NotesService saves and deletes notes locally in SharedPreferences',
      () async {
    final service = NotesService();
    final saved = await service.saveNote(
      title: 'Pengajian Ba\'da Maghrib',
      content: '○ Istiqamah membaca Al-Kahfi',
      category: '',
      uidOverride: 'test_uid_1',
    );

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('notes_test_uid_1');
    expect(raw, isNotNull);
    expect(raw, contains('Pengajian Ba\'da Maghrib'));

    await service.deleteNote(saved.id, uidOverride: 'test_uid_1');
    final afterDelete = prefs.getString('notes_test_uid_1');
    expect(afterDelete, '[]');
  });

  testWidgets('NotesListPage renders Apple Notes groups without category row',
      (WidgetTester tester) async {
    final now = DateTime.now();
    final earlier = now.subtract(const Duration(days: 3));
    final sampleNotes = [
      KajianNote(
        id: 'n1',
        title: 'Pengajian QS. Al-Kahfi',
        content: 'Keutamaan membaca Al-Kahfi di hari Jumat',
        category: 'Pengajian',
        createdAt: now,
        updatedAt: now,
      ),
      KajianNote(
        id: 'n2',
        title: 'Ringkasan Subuh',
        content: 'Target murajaah harian',
        category: 'Pribadi',
        createdAt: earlier,
        updatedAt: earlier,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: NotesListPage(
          notesStreamOverride: Stream.value(sampleNotes),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Catatan'), findsOneWidget);
    expect(find.text('Cari'), findsOneWidget);
    expect(find.text('HARI INI'), findsOneWidget);
    expect(find.text('SEBELUMNYA'), findsOneWidget);
    expect(find.text('Pengajian QS. Al-Kahfi'), findsOneWidget);
    expect(find.text('Ringkasan Subuh'), findsOneWidget);
    expect(find.text('2 Catatan'), findsOneWidget);
    expect(find.byIcon(Icons.folder_outlined), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('NoteEditorPage renders clean editor without category picker and saves',
      (WidgetTester tester) async {
    String? savedTitle;
    String? savedContent;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: NoteEditorPage(
          initialTitle: 'Pengajian QS. Al-Kahfi',
          onSaveOverride: ({
            String? id,
            required String title,
            required String content,
            required String category,
          }) async {
            savedTitle = title;
            savedContent = content;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Selesai'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Aa'), findsOneWidget);
    expect(find.text('Sisipkan Ayat'), findsOneWidget);
    expect(find.byIcon(Icons.folder_outlined), findsNothing);

    // Tap ○ checklist button
    await tester.tap(find.byIcon(Icons.radio_button_unchecked_rounded));
    await tester.pump();

    // Tap Selesai
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();

    expect(savedTitle, 'Pengajian QS. Al-Kahfi');
    expect(savedContent, contains('○ '));
  });
}

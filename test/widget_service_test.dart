import 'package:flutter_test/flutter_test.dart';
import 'package:kita_46_2/widget_service.dart';

void main() {
  group('WidgetService.parseWidgetAction', () {
    test('memetakan URI widget baru dengan benar', () {
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://widget/surah')),
        'surah',
      );
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://widget/pr13')),
        'pr13',
      );
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://widget/murottal')),
        'murottal',
      );
      expect(
        WidgetService.parseWidgetAction(
          Uri.parse('kita462://widget/toggle_play'),
        ),
        'toggle_play',
      );
    });

    test('tetap kompatibel dengan format URI lama dan null', () {
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://quran')),
        'surah',
      );
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://pr13')),
        'pr13',
      );
      expect(
        WidgetService.parseWidgetAction(Uri.parse('kita462://murottal_toggle')),
        'toggle_play',
      );
      expect(WidgetService.parseWidgetAction(null), '');
    });
  });
}

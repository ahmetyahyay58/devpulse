import 'package:devpulse/ui/capsule_nav.dart';
import 'package:devpulse/ui/language_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  CapsuleItem(Icons.insights, 'Genel Bakış'),
  CapsuleItem(Icons.query_stats, 'Analiz'),
  CapsuleItem(Icons.folder_outlined, 'Projeler'),
  CapsuleItem(Icons.emoji_events_outlined, 'Başarılar'),
  CapsuleItem(Icons.description_outlined, 'CV'),
];

void main() {
  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (900.0, 1.0)]) {
    testWidgets('menü yazısı ikonun altında ortalı ve sekmenin içinde ($width dp, x$scale)', (tester) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final (i, item) in _items.indexed) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: Size(width, 700), textScaler: TextScaler.linear(scale)),
              child: Scaffold(bottomNavigationBar: CapsuleNavBar(items: _items, selected: i, onSelect: (_) {})),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final icon = tester.getRect(find.byIcon(item.icon));
        final text = tester.getRect(find.text(item.label));
        final tab = tester.getRect(find.ancestor(of: find.byIcon(item.icon), matching: find.byType(InkWell)));
        expect(text.center.dx, closeTo(icon.center.dx, 0.6), reason: item.label);
        expect(text.left, greaterThanOrEqualTo(tab.left), reason: item.label);
        expect(text.right, lessThanOrEqualTo(tab.right), reason: item.label);
        expect(text.bottom, lessThanOrEqualTo(tab.bottom), reason: item.label);
      }
    });
  }

  test('her dil logosunun dosyası uygulamada var', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (file, _) in LanguageLogo.logos.values) {
      expect(await rootBundle.loadString('assets/lang/$file.svg'), contains('<svg'), reason: file);
    }
  });

  testWidgets('logosu olmayan dil nokta alır, hata vermez', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LanguageLogo('Diğer')));
    expect(tester.takeException(), isNull);
  });
}

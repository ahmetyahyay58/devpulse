import 'dart:io';

import 'package:devpulse/achievements/achievements_view.dart';
import 'package:devpulse/achievements/badge_art.dart';
import 'package:devpulse/achievements/badge_dialog.dart';
import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

Future<void> _open(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({}); // kutlama deposu her testte boş: taban kaydı, kutlama yok
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final backend = FakeBackend();
  await tester.pumpWidget(MaterialApp(
    home: HomeScreen(
      session: const Session(sessionToken: 'jwt', githubToken: 'gho', userId: 1, login: 'ben'),
      api: ApiClient(baseUrl: 'http://test', client: backend.client),
      healthApi: HealthApi(baseUrl: 'http://test', client: backend.client),
      onLogout: () {},
      timezone: () async => 'Europe/Istanbul',
      pollInterval: Duration.zero,
      syncStepDuration: Duration.zero,
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Başarımlar')); // alt menüdeki sekme
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rozetler bölümlere ayrılır; kilitlide ilerleme, seviyelide seviye yazar', (tester) async {
    await _open(tester);
    expect(find.byType(BadgeTile), findsNWidgets(13));
    expect(find.text('5 / 13 rozet açık'), findsOneWidget);
    for (final g in ['Zaman ve seri', 'Kod', 'Projeler', 'Birlikte', 'Gizli']) {
      expect(find.text(g), findsOneWidget, reason: g);
    }
    Finder inTile(String name, String text) =>
        find.descendant(of: find.widgetWithText(BadgeTile, name), matching: find.text(text));
    expect(inTile('Bir aylık seri', '7 / 30'), findsOneWidget);
    expect(inTile('İncelemeci', 'Bronz'), findsOneWidget);
    expect(inTile('Uzun Soluklu', 'Altın'), findsOneWidget);
    expect(find.textContaining('commit sayısını ödüllendirmez'), findsOneWidget);
  });

  testWidgets('Az kaldı: hedefe en yakın üç rozet, kalanıyla', (tester) async {
    await _open(tester);
    expect(find.text('Az kaldı'), findsOneWidget);
    expect(find.text('20 puan kaldı'), findsOneWidget); // Vitrin 80/100
    expect(find.text('60 dk kaldı'), findsOneWidget); // Maraton 180/240
    expect(find.text('1 dil kaldı'), findsOneWidget); // Çok dilli 2/3
  });

  test('Az kaldı: gece ve hafta sonu, gizli, tamamlanan ve hiç başlanmayan rozet girmez', () {
    Map<String, dynamic> b(String key, int current, int target, {bool hidden = false}) =>
        {'key': key, 'current': current, 'target': target, 'unlocked': current >= target, 'hidden': hidden};
    expect(
      closestBadges([
        b('weekend', 39, 40), b('night_owl', 29, 30), b('streak7', 7, 7), b('docs', 0, 5),
        b('gizli-1', 0, 1, hidden: true), b('license', 4, 5),
      ]).map((x) => x['key']),
      ['license'],
    );
  });

  testWidgets('rozete dokununca ortada kutu açılır: seviye yolu, oklar ve kapatma', (tester) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(BadgeTile, 'İncelemeci'));
    await tester.pumpAndSettle();
    Finder inBox(String text) => find.descendant(of: find.byType(BadgeDialog), matching: find.text(text));
    expect(find.byType(BottomSheet), findsNothing);
    expect(inBox('Bronz seviye'), findsOneWidget);
    expect(inBox('50 inceleme'), findsOneWidget);
    expect(inBox('Gümüş için 32 inceleme'), findsOneWidget);
    await tester.tap(find.byTooltip('Sonraki rozet')); // sıradaki: Gizli bölümündeki Yılbaşı
    await tester.pumpAndSettle();
    expect(inBox('Yılbaşı'), findsOneWidget);
    await tester.tap(find.byTooltip('Sonraki rozet'));
    await tester.pumpAndSettle();
    expect(inBox('Gizli rozet'), findsOneWidget);
    expect(inBox('Koşulu, açılınca görünür.'), findsOneWidget);
    await tester.tap(find.byTooltip('Sonraki rozet')); // sondan başa döner
    await tester.pumpAndSettle();
    expect(inBox('Bir haftalık seri'), findsOneWidget);
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.byType(BadgeDialog), findsNothing);
  });

  testWidgets('kutu dar ekranda ve büyük yazıda taşmaz', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
        child: child!,
      ),
      home: const BadgeDialog(badges: [
        {'key': 'reviewer', 'name': 'İncelemeci', 'description': 'Başkalarının kodunu incele (10 · 50 · 100 inceleme).',
          'current': 64, 'target': 100, 'unlocked': true, 'tier': 'gumus', 'tiers': [10, 50, 100]},
        {'key': 'streak7', 'name': 'Bir haftalık seri', 'description': '.', 'current': 1, 'target': 7, 'unlocked': false},
      ]),
    ));
    expect(tester.takeException(), isNull);
  });

  test("backend'in gönderebileceği her rozet anahtarının görünümü var", () {
    final source = File('../backend/app/metrics/achievements.py').readAsStringSync();
    final keys = RegExp(r'_(?:badge|tiered)\(\s*"([a-z0-9_]+)"').allMatches(source).map((m) => m[1]!).toSet();
    expect(keys.length, greaterThanOrEqualTo(29));
    expect(keys.difference(badgeSpecs.keys.toSet()), isEmpty);
  });

  test('gizli rozet açılmadan ne olduğu görünmez; açılınca görünür', () {
    expect(specOf({'key': 'new_year', 'hidden': true, 'unlocked': false}).icon, Icons.question_mark_rounded);
    expect(specOf({'key': 'new_year', 'hidden': true, 'unlocked': true}).icon, Icons.celebration_rounded);
  });

  test('kadran: adet sayılanda hedef kadar parça, yüzdede ve seviyelide tek parça', () {
    Map<String, dynamic> b(String key, int target, {List<int>? tiers}) =>
        {'key': key, 'current': 3, 'target': target, 'unlocked': false, 'tiers': tiers};
    expect(badgeSegments(b('streak7', 7)), 7);
    expect(badgeSegments(b('night_owl', 30)), 1);
    expect(badgeSegments(b('marathon', 240)), 1);
    expect(badgeSegments(b('tester', 10, tiers: [3, 5, 10])), 1);
    expect(badgeProgress(b('streak7', 7)), closeTo(3 / 7, 0.001));
  });

  test('kutlama: ilk açılışta taban kaydı, sonra yalnız yeni açılan rozet ve yeni seviye', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BadgeSeenStore();
    final a = {'key': 'streak7', 'unlocked': true};
    final b = {'key': 'reviewer', 'unlocked': true, 'tier': 'bronz'};
    expect(await store.takeNew([a, b]), isEmpty); // ilk açılış: kutlama yağmuru yok
    expect(await store.takeNew([a, b]), isEmpty);
    final c = {'key': 'marathon', 'unlocked': true};
    final b2 = {'key': 'reviewer', 'unlocked': true, 'tier': 'gumus'};
    expect((await store.takeNew([a, b2, c])).map((x) => x['key']), ['reviewer', 'marathon']);
  });

  testWidgets('yeni rozet kutlaması tek sefer gösterilir', (tester) async {
    SharedPreferences.setMockInitialValues({'badges_seen': ['streak7']});
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () => showBadgeCelebration(context, [
        {'key': 'marathon', 'name': 'Maraton', 'description': 'Uzun oturum.', 'unlocked': true},
        {'key': 'streak30', 'name': 'Bir aylık seri', 'description': '30 gün.', 'unlocked': true},
      ]),
      child: const Text('aç'),
    ))));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle(); // animasyon biter (sonsuz döngü yok)
    expect(find.text('Yeni rozet açıldı'), findsOneWidget);
    expect(find.text('Maraton'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('Sıradaki')); // ikinci rozet kendi kutlamasıyla gelir
    await tester.pumpAndSettle();
    expect(find.text('Bir aylık seri'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.text('Harika'));
    await tester.pumpAndSettle();
    expect(find.text('Bir aylık seri'), findsNothing);
  });

  testWidgets('animasyonlar kapalıysa kutlama son haliyle anında görünür', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: Builder(builder: (context) => TextButton(
        onPressed: () => showBadgeCelebration(context, [
          {'key': 'marathon', 'name': 'Maraton', 'description': 'Uzun oturum.', 'unlocked': true},
        ]),
        child: const Text('aç'),
      )),
    ));
    await tester.tap(find.text('aç'));
    await tester.pump();
    await tester.pump();
    final op = tester.widget<Opacity>(find.ancestor(of: find.text('Maraton'), matching: find.byType(Opacity)).first);
    expect(op.opacity, 1); // yazılar beklemeden tam görünür
  });

  testWidgets('yıl kıyası: aynı dönem, yüzde değişim, geçen yıl 0 ise yüzde yok', (tester) async {
    await _open(tester);
    expect(find.text('Yıl kıyası'), findsOneWidget);
    expect(find.text('Her iki yıl için 1 Oca - 14 Kas'), findsOneWidget);
    expect(find.text('+%50'), findsOneWidget);
    expect(find.text('aynı'), findsOneWidget);
    expect(find.text('+%133'), findsOneWidget);
    expect(find.text('-'), findsOneWidget); // repo: geçen yıl 0
    expect(find.textContaining('%50 daha fazla commit'), findsOneWidget);
  });
}

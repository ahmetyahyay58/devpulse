import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/overview/overview_section.dart';
import 'package:devpulse/screens/home_screen.dart';
import 'package:devpulse/ui/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

Future<FakeBackend> _home(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = FakeBackend();
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        session: const Session(sessionToken: 'jwt', githubToken: 'gho', userId: 1, login: 'ben'),
        api: ApiClient(baseUrl: 'http://test', client: backend.client),
        healthApi: HealthApi(baseUrl: 'http://test', client: backend.client),
        onLogout: () {},
        timezone: () async => 'Europe/Istanbul',
        pollInterval: Duration.zero,
        syncStepDuration: Duration.zero,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return backend;
}

int _overviewCalls(FakeBackend b) => b.requests.where((r) => r.url.path == '/metrics/overview').length;

void main() {
  testWidgets('aşağı çekince Genel Bakış verisi yeniden yüklenir (GitHub senkronu başlamaz)', (tester) async {
    final backend = await _home(tester);
    final before = _overviewCalls(backend);
    final syncsBefore = backend.requests.where((r) => r.method == 'POST' && r.url.path == '/sync').length;

    await tester.fling(find.text('Merhaba, ben'), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();

    expect(_overviewCalls(backend), before + 1);
    expect(backend.requests.where((r) => r.method == 'POST' && r.url.path == '/sync').length, syncsBefore);
  });

  testWidgets('aşağı kaydırınca selamlama üst çubuğa geçer', (tester) async {
    await _home(tester);
    Opacity mini() =>
        tester.widget<Opacity>(find.ancestor(of: find.text('  · Merhaba, ben'), matching: find.byType(Opacity)).first);
    expect(mini().opacity, 0); // başta görünmez
    await tester.drag(find.text('Merhaba, ben'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(mini().opacity, 1); // kaydırınca üst çubukta
  });

  testWidgets('yana kaydırınca komşu sekmeye geçilir; uçlarda kalır; kısa kaydırma bir şey yapmaz', (tester) async {
    await _home(tester);
    int tab() => tester.widget<IndexedStack>(find.byType(IndexedStack).first).index!;
    final center = tester.getCenter(find.byType(Scaffold).first);
    Future<void> swipe(double dx) async {
      await tester.flingFrom(center, Offset(dx, 0), 1200);
      await tester.pumpAndSettle();
    }

    expect(tab(), 0);
    await swipe(200); // sağa: soldaki sekme yok
    expect(tab(), 0);
    await swipe(-200); // sola: Analiz
    expect(tab(), 1);

    await tester.dragFrom(center, const Offset(-40, 0)); // kısa ve yavaş: geçiş yok
    await tester.pumpAndSettle();
    expect(tab(), 1);

    for (var i = 0; i < 5; i++) {
      await swipe(-200);
    }
    expect(tab(), 4); // CV'de durur
    await swipe(200); // sağa: Başarımlar
    expect(tab(), 3);
  });

  testWidgets('sekme geçişi: sayfa tek yönde kayar (geri sekmez), kartlar yeniden oynamaz', (tester) async {
    await _home(tester);
    await tester.tap(find.byIcon(Icons.query_stats).last); // Analiz bir kez açılmış olsun
    await tester.pumpAndSettle();
    Motion.testMode = false;
    addTearDown(() => Motion.testMode = true);

    await tester.tap(find.byIcon(Icons.insights).last);
    await tester.pump();
    final xs = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      xs.add(tester.getTopLeft(find.byType(OverviewSection)).dx);
    }
    expect(xs.first, lessThan(xs.last)); // soldan geldi
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThanOrEqualTo(xs[i - 1])); // hedefi geçip geri dönmez
    }
    expect(tester.hasRunningAnimations, isFalse); // 0,64 sn sonra hiçbir hareket kalmaz
  });
}

import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/screens/home_screen.dart';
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
}

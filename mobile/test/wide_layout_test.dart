import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

Future<void> _home(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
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
}

// KPI kartındaki yazı (üstteki senkron kartında da "Repo" geçer): sayfadaki son eşleşme.
double _y(WidgetTester tester, String text) => tester.getTopLeft(find.text(text).last).dy;

void main() {
  testWidgets('geniş ekranda (web sunumu) KPI\'lar tek sırada, taşma yok', (tester) async {
    await _home(tester, const Size(1280, 2400));
    expect(_y(tester, 'Toplam commit'), closeTo(_y(tester, 'Repo'), 1)); // aynı sıra
    expect(tester.takeException(), isNull);
  });

  testWidgets('telefonda KPI\'lar 2x2 (düzen değişmedi)', (tester) async {
    await _home(tester, const Size(420, 2400));
    expect(_y(tester, 'Repo'), greaterThan(_y(tester, 'Toplam commit') + 20)); // ikinci sırada
  });
}

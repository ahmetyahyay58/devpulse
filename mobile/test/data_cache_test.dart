import 'dart:async';
import 'dart:convert';

import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/data_cache.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/auth_service.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/main.dart';
import 'package:devpulse/overview/overview_controller.dart';
import 'package:devpulse/projects/projects_controller.dart';
import 'package:devpulse/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

const _session = Session(sessionToken: 'jwt', githubToken: 'gho', userId: 3, login: 'ben');

/// Sahte sunucunun Genel Bakış ve Projeler cevaplarını cihaz kopyasına yazar (önceki açılış gibi).
Future<void> _fillCache(FakeBackend backend, DateTime savedAt) async {
  final entries = <String, Map<String, dynamic>>{};
  for (final p in [...OverviewController.paths, ProjectsController.path]) {
    final resp = await backend.client.get(Uri.parse('http://test$p'));
    entries[p] = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
  }
  await DataCache(_session.userId, now: () => savedAt).write(entries);
  backend.requests.clear();
}

int _overviewCalls(FakeBackend b) => b.requests.where((r) => r.url.path == '/metrics/overview').length;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'onboarding_seen': true}));

  test('yazılan okunur, yeni yazım eskiyle birleşir, kullanıcıya göre ayrıdır, çıkışta silinir', () async {
    final t = DateTime(2026, 12, 1, 10);
    await DataCache(1, now: () => t).write({'/a': {'x': 1}});
    await DataCache(1, now: () => t.add(const Duration(hours: 1))).write({'/b': {'y': 2}});
    final c = (await DataCache(1).read())!;
    expect(c.entries.keys, ['/a', '/b']);
    expect(c.savedAt, t.add(const Duration(hours: 1)));
    expect(c.all(['/a', '/b']), [{'x': 1}, {'y': 2}]);
    expect(c.all(['/a', '/c']), isNull); // eksik adres: kopya kullanılmaz
    expect(await DataCache(2).read(), isNull); // başka hesabın kopyası yok

    final auth = AuthService(api: ApiClient(baseUrl: 'http://test'), store: MemorySessionStore());
    await auth.logout();
    expect(await DataCache(1).read(), isNull);
  });

  test('bozuk kayıt yok sayılır', () async {
    SharedPreferences.setMockInitialValues({'data_cache_v1_1': '{bozuk'});
    expect(await DataCache(1).read(), isNull);
  });

  test('geçen süre yazısı', () {
    final now = DateTime(2026, 12, 4, 12);
    expect(agoText(now.subtract(const Duration(seconds: 20)), now), 'az önce');
    expect(agoText(now.subtract(const Duration(minutes: 5)), now), '5 dk önce');
    expect(agoText(now.subtract(const Duration(hours: 3)), now), '3 sa önce');
    expect(agoText(now.subtract(const Duration(days: 2)), now), '2 gün önce');
  });

  testWidgets('kayıtlı oturum + cihazda veri: sunucu uyurken ana ekran hemen açılır, uyanınca yenilenir',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    await tester.runAsync(() => _fillCache(backend, DateTime.now().subtract(const Duration(hours: 2))));
    final store = MemorySessionStore();
    await store.write(_session);

    final wake = Completer<http.Response>();
    final healthClient = MockClient((_) => wake.future); // sunucu uyuyor: /health cevap vermiyor
    await tester.pumpWidget(DevPulseApp(
      auth: AuthService(
        api: ApiClient(baseUrl: 'http://test', client: backend.client),
        store: store,
        browserAuth: (url, scheme) async => '',
      ),
      healthApi: HealthApi(baseUrl: 'http://test', client: healthClient),
    ));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('Sunucu uyanıyor…'), findsNothing); // bekleme ekranı yok
    expect(find.text('Merhaba, ben'), findsOneWidget);
    expect(find.text('Son güncelleme: 2 sa önce · sunucu uyanıyor…'), findsOneWidget);
    expect(_overviewCalls(backend), 0); // sunucu uyanmadan istek atılmaz

    wake.complete(http.Response('{"status":"ok","database":"ok"}', 200));
    await tester.pumpAndSettle();
    expect(_overviewCalls(backend), 1);
    expect(find.textContaining('Son güncelleme'), findsNothing); // veri taze
  });

  testWidgets('sunucuya ulaşılamazsa cihazdaki veri kalır, hata yerine not görünür', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    await tester.runAsync(() => _fillCache(backend, DateTime.now().subtract(const Duration(days: 1))));
    backend.down = true;

    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        session: _session,
        api: ApiClient(baseUrl: 'http://test', client: backend.client),
        healthApi: HealthApi(baseUrl: 'http://test', client: backend.client),
        onLogout: () {},
        timezone: () async => 'Europe/Istanbul',
        pollInterval: Duration.zero,
        syncStepDuration: Duration.zero,
        cache: DataCache(_session.userId),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Son güncelleme: 1 gün önce · sunucuya ulaşılamadı; aşağı çekerek yenile'), findsOneWidget);
    // Hata yalnız senkron kartında (son senkron sorulamadı); Genel Bakış verinin yerine hata koymaz.
    expect(find.text(ApiException.networkMessage), findsOneWidget);
    expect(find.text('Toplam commit'), findsWidgets); // cihazdaki veri ekranda
    expect(find.textContaining('Henüz verin çekilmedi'), findsNothing); // senkron durumu bilinmiyor

    await tester.tap(find.byTooltip('Projeler'));
    await tester.pumpAndSettle();
    expect(find.text('eksikli-repo'), findsOneWidget);
    expect(find.textContaining('sunucuya ulaşılamadı'), findsOneWidget);
  });
}

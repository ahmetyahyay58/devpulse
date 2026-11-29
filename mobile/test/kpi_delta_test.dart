import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/overview/charts.dart';
import 'package:devpulse/overview/overview_controller.dart';
import 'package:devpulse/overview/overview_section.dart';
import 'package:devpulse/ui/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

void main() {
  test('fark yalnız senkron sonrası yüklemede: önceki KPI saklanır, sıradan yenilemede boşalır', () async {
    final backend = FakeBackend();
    final c = OverviewController(
      api: ApiClient(baseUrl: 'http://test', client: backend.client),
      onUnauthorized: () {},
    );
    await c.load();
    expect(c.previousKpi, isNull); // ilk yükleme: kıyas yok
    final before = c.overview!.kpi['total_commits']!;

    c.markResync();
    await c.load();
    expect(c.previousKpi!['total_commits'], before); // senkron sonrası: eski değer elde

    await c.load();
    expect(c.previousKpi, isNull); // sıradan yenileme: fark gösterilmez
  });

  test('haftalık commit serisi: değişim noktası haftalarından, en çok 12 hafta, eskiden yeniye', () async {
    final backend = FakeBackend();
    final c = OverviewController(
      api: ApiClient(baseUrl: 'http://test', client: backend.client),
      onUnauthorized: () {},
    );
    await c.load();
    final weeks = (backend.changePoints['weeks'] as List).map((w) => (w as Map)['commits'] as int).toList();
    final expected = weeks.length <= 12 ? weeks : weeks.sublist(weeks.length - 12);
    expect(c.weeklyCommits, expected);
  });

  testWidgets('senkron sonrası KPI yanında fark çipi; çizginin kaynağı yazılı', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final c = OverviewController(
      api: ApiClient(baseUrl: 'http://test', client: backend.client),
      onUnauthorized: () {},
    );
    await c.load();
    final before = c.overview!.kpi['total_commits']!;
    backend.overview = {
      ...backend.overview,
      'kpi': {...(backend.overview['kpi'] as Map), 'total_commits': before + 12},
    };
    c.markResync();
    await c.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: OverviewSection(controller: c)),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(DeltaChip), findsOneWidget); // yalnız değişen KPI'da
    expect(find.text('+12'), findsOneWidget);
    expect(find.byType(Sparkline), findsOneWidget);
    expect(find.textContaining('haftalık commit sayısı'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // çip solar (zamanlayıcı biter)
  });
}

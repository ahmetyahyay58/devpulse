import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/overview/charts.dart';
import 'package:devpulse/projects/project_widgets.dart';
import 'package:devpulse/projects/projects_models.dart';
import 'package:devpulse/screens/home_screen.dart';
import 'package:devpulse/ui/open_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

Future<void> _openProjects(WidgetTester tester, FakeBackend backend, {bool demo = false}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: HomeScreen(
      session: Session(sessionToken: 'jwt', githubToken: demo ? null : 'gho', userId: 1, login: 'ben'),
      api: ApiClient(baseUrl: 'http://test', client: backend.client),
      healthApi: HealthApi(baseUrl: 'http://test', client: backend.client),
      onLogout: () {},
      timezone: () async => 'Europe/Istanbul',
      pollInterval: Duration.zero,
      syncStepDuration: Duration.zero,
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Projeler'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Projeler sekmesi: özet ve eksik sayıları', (tester) async {
    await _openProjects(tester, FakeBackend());
    expect(find.text('Proje sağlığı'), findsOneWidget);
    expect(find.textContaining('ortalama skoru 70/100'), findsOneWidget);
    expect(find.text('Lisans eksik'), findsOneWidget);
    expect(find.text('2/2 repo'), findsOneWidget);
    expect(find.text('README eksik'), findsNothing); // hiçbir repoda eksik değil: satır yok
  });

  testWidgets('liste: en eksikli önce, skor, durum etiketi ve eksik sayısı', (tester) async {
    await _openProjects(tester, FakeBackend());
    final first = tester.getTopLeft(find.text('eksikli-repo')).dy;
    final second = tester.getTopLeft(find.text('iyi-repo')).dy;
    expect(first, lessThan(second));

    expect(tester.widgetList<ScoreRing>(find.byType(ScoreRing)).map((r) => r.score), [60, 80]);
    expect(find.text('Python'), findsNWidgets(3));
    expect(find.text('4 commit · 2 eksik'), findsOneWidget);
    expect(find.byTooltip('Topic: eksik'), findsNothing); // eksiklerin simgesi yalnız detayda
    expect(find.byTooltip('README: var'), findsWidgets); // tamamlananlar kartta
    expect(find.byIcon(Icons.cancel), findsNothing); // kartta çarpı yok
    expect(find.byTooltip('Son 12 hafta: 4 commit'), findsNWidgets(2));
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Arşiv'), findsOneWidget);
    expect(find.text('Durağan'), findsOneWidget); // katki-repo
    expect(find.text('Topic: eksik'), findsNothing); // kontroller detayda
  });

  testWidgets('durum süzgeci: seçilen durumdaki repolar kalır, Hepsi geri getirir', (tester) async {
    await _openProjects(tester, FakeBackend());
    await tester.tap(find.text('Arşiv 1'));
    await tester.pumpAndSettle();
    expect(find.text('iyi-repo'), findsOneWidget);
    expect(find.text('eksikli-repo'), findsNothing);
    expect(find.text('Puanlanmayan repolar'), findsNothing); // boş bölümün başlığı da yok
    await tester.tap(find.text('Hepsi 3'));
    await tester.pumpAndSettle();
    expect(find.text('eksikli-repo'), findsOneWidget);
  });

  testWidgets('durum rozeti: yeni push dolu alev, eski push çizgi alev, durağan duraklatma', (tester) async {
    Project p(String state, int days) => Project.fromJson(
      FakeBackend.project('r', null, const [], state: state)..['days_since_push'] = days,
    );
    await tester.pumpWidget(MaterialApp(
      home: Column(children: [
        StateChip(project: p('aktif', 14)),
        StateChip(project: p('aktif', 15)),
        StateChip(project: p('durgun', 200)),
      ]),
    ));
    expect(find.byIcon(Icons.local_fire_department), findsOneWidget);
    expect(find.byIcon(Icons.local_fire_department_outlined), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
    expect(find.byTooltip('Durağan · son push 200 gün önce'), findsOneWidget);
  });

  testWidgets('repoya dokununca detay: halka, öneri, kontroller, topic, 12 hafta', (tester) async {
    await _openProjects(tester, FakeBackend());
    await tester.tap(find.text('eksikli-repo'));
    await tester.pumpAndSettle();

    expect(find.byType(ScoreRing), findsOneWidget);
    expect(tester.widget<ScoreRing>(find.byType(ScoreRing)).score, 60);
    expect(find.text('Şu eksikleri kapatırsan skor 40 puan artar: Lisans, Topic.'), findsOneWidget);
    expect(find.text('Topic: eksik'), findsOneWidget);
    expect(find.text('Topic ekle.'), findsOneWidget);
    expect(find.text('README: var'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'flutter'), findsOneWidget);
    expect(find.text('Son 12 hafta'), findsOneWidget);
    expect(find.text('4 commit'), findsOneWidget); // 12 haftalık toplam
    expect(tester.widget<BarChart>(find.byType(BarChart)).values.length, 12);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Proje sağlığı'), findsOneWidget); // listeye dönüldü
  });

  testWidgets("eksiğin yanında GitHub'da düzelt: lisans Community sayfası, topic repo sayfası", (tester) async {
    final opened = <Uri>[];
    final original = openExternal;
    openExternal = (uri) async {
      opened.add(uri);
      return true;
    };
    addTearDown(() => openExternal = original);

    await _openProjects(tester, FakeBackend());
    await tester.tap(find.text('eksikli-repo'));
    await tester.pumpAndSettle();

    final fix = find.text("GitHub'da düzelt");
    expect(fix, findsNWidgets(2)); // yalnız eksik olan iki kontrolde (Lisans, Topic)
    await tester.tap(fix.first);
    await tester.tap(fix.last);
    await tester.tap(find.byTooltip("GitHub'da aç"));
    expect(opened.map((u) => '$u'), [
      'https://github.com/ben/eksikli-repo/community',
      'https://github.com/ben/eksikli-repo',
      'https://github.com/ben/eksikli-repo',
    ]);
  });

  testWidgets('demo kullanıcıda GitHub bağlantıları yok (sentetik repolar)', (tester) async {
    await _openProjects(tester, FakeBackend(), demo: true);
    await tester.tap(find.text('eksikli-repo'));
    await tester.pumpAndSettle();
    expect(find.text("GitHub'da düzelt"), findsNothing);
    expect(find.byTooltip("GitHub'da aç"), findsNothing);
  });

  testWidgets('Gelişim: ilk kayıtla kıyas, skor çizgisi, kapatılan ve yeni eksikler', (tester) async {
    await _openProjects(tester, FakeBackend());
    await tester.tap(find.text('eksikli-repo'));
    await tester.pumpAndSettle();
    expect(find.text('Gelişim'), findsOneWidget);
    expect(find.text('İlk kayıt (13.11.2026): skor 30. Şimdi: 60.'), findsOneWidget);
    expect(tester.widget<Sparkline>(find.byType(Sparkline)).values, [30, 60]);
    expect(find.text('13.11 · 30'), findsOneWidget);
    expect(find.text('20.11 · 60'), findsOneWidget);
    expect(find.text('Kapatılan: README'), findsOneWidget);
    expect(find.text('Yeni eksik: Açıklama'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('iyi-repo'));
    await tester.pumpAndSettle();
    expect(find.text('Gelişim'), findsNothing); // geçmiş kaydı yok: kart yok
  });

  testWidgets('12 haftada commit yoksa çubuk yerine yazı', (tester) async {
    await _openProjects(tester, FakeBackend());
    await tester.tap(find.text('iyi-repo'));
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsNothing);
    expect(find.text('Son 12 haftada bu repoya commit atmadın.'), findsOneWidget);
    expect(find.byType(Chip), findsNothing); // topic yok: kart gösterilmez
  });

  testWidgets('puanlanmayan repo gerekçesiyle ayrı listelenir, detayda halka yok', (tester) async {
    await _openProjects(tester, FakeBackend());
    expect(find.text('Puanlanmayan repolar'), findsOneWidget);
    expect(find.text('4 commit'), findsOneWidget);
    await tester.tap(find.text('katki-repo'));
    await tester.pumpAndSettle();
    expect(find.text('Puanlanmıyor'), findsOneWidget);
    expect(find.text('Başkasına ait repo.'), findsOneWidget);
    expect(find.byType(ScoreRing), findsNothing);
  });

  testWidgets('senkron bitince Projeler de yenilenir', (tester) async {
    final backend = FakeBackend();
    await _openProjects(tester, backend);
    expect(backend.projectsCalls, 1);

    await tester.tap(find.byTooltip('Genel Bakış')); // alt menüdeki sekme
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Yeniden senkronla'));
    await tester.pumpAndSettle();
    expect(backend.projectsCalls, 2);
  });

  testWidgets('Liste / Kümeler: kümeler adıyla, repolarıyla ve yöntem notuyla', (tester) async {
    final backend = FakeBackend();
    await _openProjects(tester, backend);
    await tester.tap(find.text('Kümeler'));
    await tester.pumpAndSettle();
    expect(backend.requests.last.url.path, '/projects/clusters');
    expect(find.text('Aktif, belgeli'), findsOneWidget);
    expect(find.text('Durağan, belgesi eksik'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'eski-odev'), findsOneWidget);
    expect(find.textContaining('son push 400 gün önce · puan -'), findsOneWidget);
    expect(find.textContaining('az repo olduğu için'), findsOneWidget);
    expect(find.text('Proje sağlığı'), findsNothing); // liste görünümü gizli

    await tester.tap(find.text('Liste'));
    await tester.pumpAndSettle();
    expect(find.text('Proje sağlığı'), findsOneWidget);
  });
}

import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/projects/next_step_card.dart';
import 'package:devpulse/projects/project_detail_screen.dart';
import 'package:devpulse/projects/projects_controller.dart';
import 'package:devpulse/projects/projects_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

/// Ağırlıklar gerçek tablodaki gibi; [missing] eksik, [unknown] bilinmeyen kontroller.
Project _p(String name, List<String> missing, {String state = 'aktif', int days = 3, List<String> unknown = const []}) {
  const w = {'readme': 30, 'readme_content': 15, 'description': 20, 'license': 20, 'topics': 15};
  final checks = [
    for (final e in w.entries)
      ProjectCheck(
        key: e.key,
        label: e.key,
        weight: e.value,
        status: unknown.contains(e.key) ? 'unknown' : (missing.contains(e.key) ? 'missing' : 'ok'),
      ),
  ];
  final known = checks.where((c) => c.status != 'unknown').fold(0, (a, c) => a + c.weight);
  final ok = checks.where((c) => c.status == 'ok').fold(0, (a, c) => a + c.weight);
  return Project(
    name: name, language: null, isPrivate: false, isFork: false, scored: true, notScoredReason: null,
    score: (ok / known * 100).round(), checks: checks, daysSincePush: days, commitCount: 1, state: state,
  );
}

void main() {
  test('en çok puan kazandıran eksik seçilir', () {
    final s = NextStep.of([_p('a', ['topics']), _p('b', ['license', 'topics']), _p('c', ['readme'])])!;
    expect((s.project.name, s.check.key, s.gain), ('c', 'readme', 30));
  });

  test('arşivli repo atlanır; eşitlikte en son push alan repo öne geçer', () {
    final s = NextStep.of([
      _p('arsiv', ['readme'], state: 'arsiv'),
      _p('eski', ['license'], days: 40),
      _p('yeni', ['license'], days: 2),
    ])!;
    expect(s.project.name, 'yeni');
  });

  test('bilinmeyen kontrol hesaptan çıkar; eksik yoksa sonuç yok', () {
    final s = NextStep.of([_p('a', ['license'], unknown: ['readme_content'])])!;
    expect(s.gain, 24); // 65/85 = 76 → 100
    expect(NextStep.of([_p('a', [])]), isNull);
    expect(NextStep.of(const []), isNull);
  });

  testWidgets('kart eksiği gösterir, dokununca proje açılır', (tester) async {
    final c = ProjectsController(
      api: ApiClient(baseUrl: 'http://test', client: FakeBackend().client),
      onUnauthorized: () {},
    );
    addTearDown(c.dispose);
    await tester.runAsync(c.load);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NextStepCard(controller: c))));
    await tester.pumpAndSettle();
    expect(find.text('Lisans ekle'), findsOneWidget);
    expect(find.text('+25 puan'), findsOneWidget);
    await tester.tap(find.text('Lisans ekle'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

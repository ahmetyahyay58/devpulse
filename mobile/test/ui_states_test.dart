import 'package:devpulse/overview/metric_card.dart';
import 'package:devpulse/overview/overview_models.dart';
import 'package:devpulse/ui/brand_loader.dart';
import 'package:devpulse/ui/empty_state.dart';
import 'package:devpulse/ui/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('veri yeterliliği rozeti: üç durum, her biri ikon ve yazıyla', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            SufficiencyBadge(Sufficiency.normal),
            SufficiencyBadge(Sufficiency.low),
            SufficiencyBadge(Sufficiency.none),
          ],
        ),
      ),
    );
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('Düşük güven'), findsOneWidget);
    expect(find.text('Yeterli veri yok'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
  });

  testWidgets('iskelet: ekran okuyucuya "Yükleniyor" der; animasyonsuz kipte durgun (test bitebilir)', (tester) async {
    await tester.pumpWidget(_wrap(const SingleChildScrollView(child: SkeletonList.overview())));
    expect(find.bySemanticsLabel('Yükleniyor'), findsOneWidget);
    await tester.pumpAndSettle(); // tekrar eden ışık testte çalışmaz; takılmaz
  });

  testWidgets('boş durum çizimi iki türde de çizilir', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            EmptyIllustration(kind: EmptyKind.none),
            EmptyIllustration(kind: EmptyKind.partial),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EmptyIllustration), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('açılış ekranı: logo ve DevPulse yazısı', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BrandLoader()));
    expect(find.bySemanticsLabel('DevPulse'), findsOneWidget);
    expect(find.byType(PulseLoader), findsOneWidget);
  });
}

import 'package:devpulse/ai/ai_controller.dart';
import 'package:devpulse/api/sync_api.dart';
import 'package:devpulse/notify/weekly_notifications.dart';
import 'package:devpulse/notify/weekly_widgets.dart';
import 'package:devpulse/overview/overview_models.dart';
import 'package:devpulse/sync/sync_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class FakeReminder implements WeeklyReminder {
  FakeReminder({this.grant = true});
  final bool grant;
  bool on = false;
  final calls = <bool>[];
  @override
  bool get supported => true;
  @override
  Future<bool> isEnabled() async => on;
  @override
  Future<bool> setEnabled(bool enabled) async {
    calls.add(enabled);
    if (enabled && !grant) return false;
    on = enabled;
    return true;
  }
}

Future<void> _pump(WidgetTester tester, WeeklyReminder r) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: WeeklyReminderTile(reminder: r))));
  await tester.pumpAndSettle();
}

void main() {
  test('bir sonraki Pazartesi 10:00', () {
    tzdata.initializeTimeZones();
    final ist = tz.getLocation('Europe/Istanbul');
    final wed = tz.TZDateTime(ist, 2026, 11, 18, 15); // Çarşamba
    expect(LocalWeeklyReminder.nextMonday10(wed), tz.TZDateTime(ist, 2026, 11, 23, 10));
    final monEarly = tz.TZDateTime(ist, 2026, 11, 23, 9);
    expect(LocalWeeklyReminder.nextMonday10(monEarly), tz.TZDateTime(ist, 2026, 11, 23, 10));
    final monLate = tz.TZDateTime(ist, 2026, 11, 23, 11);
    expect(LocalWeeklyReminder.nextMonday10(monLate), tz.TZDateTime(ist, 2026, 11, 30, 10));
  });

  testWidgets('anahtar: açınca planlanır, kapatınca iptal', (tester) async {
    final r = FakeReminder();
    await _pump(tester, r);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(r.calls, [true]);
    expect(find.text('Haftalık bildirim açıldı.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(r.calls, [true, false]);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('izin verilmezse anahtar kapalı kalır ve söylenir', (tester) async {
    final r = FakeReminder(grant: false);
    await _pump(tester, r);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(find.text('Bildirim açılamadı: izin verilmedi.'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  group('Haftan ve serin kartı', () {
    MetricSection continuity(int current, int longest, [String sufficiency = 'normal']) => MetricSection.fromJson({
          'sufficiency': sufficiency, 'basis': '33 commit', 'summary': '', 'how': '',
          'current_streak': current, 'longest_streak': longest,
        });
    // 2026-11-09 Pazartesi; bugün Çarşamba. Pazartesi ve Çarşamba commit var.
    Map<String, dynamic> week({bool dates = true}) => {
          'this_week': {
            'start': '2026-11-09', 'end': '2026-11-11', 'commits': 5, 'active_days': 2,
            if (dates) 'active_dates': ['2026-11-09', '2026-11-11'],
          },
          'last_week': {'commits': 3, 'active_days': 3},
          'summary': '',
        };
    Future<void> pump(WidgetTester tester, Map<String, dynamic> weekly, MetricSection c, {double scale = 1}) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: Scaffold(body: ListView(children: [WeekStreakCard(weekly: weekly, continuity: c)])),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('seri, günler ve geçen haftanın aynı günleri', (tester) async {
      await pump(tester, week(), continuity(2, 9));
      expect(find.text('2 gün'), findsOneWidget);
      expect(find.text('güncel seri, en uzunu 9 gün'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('Pazartesi: commit var')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Salı: commit yok')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Perşembe: henüz gelmedi')), findsOneWidget);
      expect(find.textContaining('Bu hafta 5 commit, geçen haftanın aynı günlerinde 3', findRichText: true),
          findsOneWidget);
    });

    testWidgets('seri yoksa alev sönük; veri yetersizse sayı öne çıkmaz', (tester) async {
      await pump(tester, week(), continuity(0, 9));
      expect(find.text('Şu an serin yok'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_outlined), findsOneWidget);
      await pump(tester, week(), continuity(1, 1, 'yetersiz'));
      expect(find.text('1 gün'), findsNothing);
      expect(find.textContaining('yeterli veri yok'), findsOneWidget);
    });

    testWidgets('eski kopyada gün listesi yoksa daireler gizlenir', (tester) async {
      await pump(tester, week(dates: false), continuity(2, 9));
      expect(find.text('Pt'), findsNothing);
      expect(find.text('2 gün'), findsOneWidget);
    });

    testWidgets('dar ekran ve 2 kat yazıda taşmaz', (tester) async {
      await pump(tester, week(), continuity(128, 365), scale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  test('senkron zamanı: bugün, dün, tarih', () {
    final now = DateTime(2026, 12, 23, 14);
    expect(syncTimeText(DateTime(2026, 12, 23, 13, 6), now), 'bugün 13:06');
    expect(syncTimeText(DateTime(2026, 12, 22, 9, 5), now), 'dün 09:05');
    expect(syncTimeText(DateTime(2026, 12, 1, 9, 5), now), '01.12.2026 09:05');
    expect(syncTimeText(null, now), '-');
  });

  testWidgets('Son senkronun sayıları (Profil)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SyncStats(
          job: SyncJob(
            id: 1, status: 'done', progress: 1, reposTotal: 7, reposDone: 7, reposSkipped: 5, commitsInserted: 6,
            calendarDays: 116, requestCount: 3, totalDurationMs: 900, error: null, finishedAt: DateTime(2026, 12, 1),
          ),
        ),
      ),
    ));
    expect(find.text('7 (5 değişmemiş)'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('3 · 0.9 sn'), findsOneWidget);
  });

  test('kalan yapay zekâ hakkı yalnız son 5 hakta yazılır', () {
    expect(remainingNote(null), isNull);
    expect(remainingNote(6), isNull);
    expect(remainingNote(5), 'Bugün 5 hakkın kaldı');
    expect(remainingNote(0), contains('yarın yenilenir'));
  });
}

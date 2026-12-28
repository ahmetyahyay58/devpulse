import 'package:flutter/material.dart';

import '../ui/empty_state.dart';
import '../ui/motion.dart';
import '../ui/responsive.dart';
import '../ui/theme_settings.dart';
import 'charts.dart';
import 'commit_types_card.dart';
import 'metric_card.dart';
import 'overview_controller.dart';
import 'overview_models.dart';

/// Genel Bakış: KPI'lar, katkı takvimi ve commit türleri.
/// (Süreklilik, ritim, oturum ve olağan dışı günler Analiz → Metrikler'de.)
class OverviewSection extends StatelessWidget {
  const OverviewSection({super.key, required this.controller});

  final OverviewController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final o = controller.overview;
        if (o == null) {
          if (controller.error != null) return _error(context);
          return const SkeletonList.overview(); // kartların taslağı, üzerinden ışık geçer
        }
        if (o.kpi['total_commits'] == 0) {
          // Boş durum: nabız düz (çizim), anlamı yazı taşır.
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(children: [
                EmptyIllustration(kind: EmptyKind.none),
                SizedBox(height: 14),
                Text(
                  'Henüz commit verin yok. Yukarıdan senkronu başlatınca Genel Bakış burada görünecek.',
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _KpiGrid(
              kpi: o.kpi,
              longestStreak: o.continuity.raw['longest_streak'],
              previous: controller.previousKpi,
              weeklyCommits: controller.weeklyCommits,
            ),
            const SizedBox(height: 12),
            // Geniş ekranda takvim ve commit türleri yan yana; telefonda alt alta.
            TwoColumns(
              children: [
                if (controller.calendar != null)
                  Rise(
                    index: 5,
                    child: _CalendarCard(data: controller.calendar!, anomalyDays: _anomalyDays()),
                  ),
                if (controller.commitTypes != null)
                  Rise(index: 6, child: CommitTypesCard(section: controller.commitTypes!)),
              ],
            ),
          ],
        );
      },
    );
  }

  /// Olağan dışı yoğun günler (anomali kartındaki işaretli günler); takvimde halkayla gösterilir.
  Set<DateTime> _anomalyDays() {
    final flagged = controller.anomalies?.raw['flagged'] as List? ?? const [];
    return {for (final a in flagged) DateTime.parse((a as Map)['day'] as String)};
  }

  Widget _error(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(controller.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(onPressed: controller.load, child: const Text('Tekrar dene')),
        ],
      ),
    ),
  );
}

/// Dört KPI kartı, 2x2 ızgara: toplam commit, aktif gün, en uzun seri, repo.
/// (Güncel seri ve son 30 gün Süreklilik kartında.)
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.kpi, required this.longestStreak, this.previous, this.weeklyCommits = const []});
  final Map<String, int> kpi;
  final Object? longestStreak; // Süreklilik bölümünden (gün)
  final Map<String, int>? previous; // senkrondan önceki KPI'lar (yalnız senkron sonrası)
  final List<int> weeklyCommits; // son 12 hafta, haftalık commit (değişim noktası serisi)

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Her kutu sırayla yükselir, sayı 0'dan sayarak gelir, basınca hafifçe küçülür.
    // Senkron sonrası: eski değerden yenisine sayar, yanında fark ("+12" / "−3") görünür.
    var order = 0;
    Widget tile(String label, Object? value, IconData icon, Color color, [String unit = '', String? key, List<int>? spark]) {
      final i = order++;
      final before = key == null ? null : previous?[key];
      final delta = value is int && before != null ? value - before : 0;
      return Expanded(
        child: Rise(
          index: 1 + i,
          child: Pressable(
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: value is int
                      ? Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                        CountUp(
                          value: value,
                          from: before ?? 0,
                          delayMs: 80 + i * Motion.stagger,
                          style: theme.textTheme.headlineSmall,
                          suffix: unit.isEmpty ? '' : ' $unit',
                          suffixStyle: theme.textTheme.bodyMedium,
                        ),
                        if (delta != 0) DeltaChip(delta: delta, color: changeColor(context)),
                      ])
                      : Text.rich(TextSpan(children: [
                        TextSpan(text: '${value ?? '-'}', style: theme.textTheme.headlineSmall),
                        if (unit.isNotEmpty) TextSpan(text: ' $unit', style: theme.textTheme.bodyMedium),
                      ]))),
                      // Simge yalnız kutuları ayırt ettirir; anlamı etiket söyler.
                      IconTile(icon: icon, color: color),
                    ]),
                    Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    if (spark != null && spark.length >= 2) ...[const SizedBox(height: 4), Sparkline(values: spark)],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Telefonda 2x2, geniş ekranda tek sıra.
        ...() {
          final total = tile('Toplam commit', kpi['total_commits'], Icons.commit, theme.colorScheme.primary, '', 'total_commits', weeklyCommits);
          final active = tile('Aktif gün', kpi['active_days'], Icons.event_available, theme.colorScheme.primary, '', 'active_days');
          final streak = tile('En uzun seri', longestStreak, Icons.timeline, theme.colorScheme.primary, 'gün');
          final repos = tile('Repo', kpi['repos'], Icons.folder_copy_outlined, theme.colorScheme.primary, '', 'repos');
          const gap = SizedBox(width: 8);
          if (isWide(context)) {
            return [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [total, gap, active, gap, streak, gap, repos]),
            ];
          }
          return [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [total, gap, active]),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [streak, gap, repos]),
          ];
        }(),
        const SizedBox(height: 8),
        // Çizginin kaynağı yazılı: yalnız gerçek haftalık seri olan KPI'da çizgi var.
        if (weeklyCommits.length >= 2)
          Text(
            'Çizgi: son ${weeklyCommits.length} haftanın haftalık commit sayısı.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        Text(
          'Commit sayısı üretkenliği ya da kaliteyi ölçmez; yalnızca çalışma alışkanlığını betimler.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.data, this.anomalyDays = const {}});
  final CalendarData data;
  final Set<DateTime> anomalyDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = data.days.where((d) => anomalyDays.contains(d.$1)).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Katkı takvimi', style: theme.textTheme.titleMedium),
            Text('Son 30 haftada ${data.total} katkı', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            ContributionHeatmap(days: data.days, highlighted: anomalyDays),
            if (shown > 0) ...[
              const SizedBox(height: 4),
              // Halka tek başına anlam taşımasın: lejantta yazıyla açıklanır.
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      border: Border.all(color: ChartColors.anomaly, width: 1.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('Olağan dışı yoğun gün ($shown)', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(data.note, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

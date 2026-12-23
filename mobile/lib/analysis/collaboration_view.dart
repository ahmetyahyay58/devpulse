import 'package:flutter/material.dart';
import '../ui/responsive.dart';
import '../ui/motion.dart';

import '../ai/ai_features.dart';

import '../overview/charts.dart';
import '../overview/metric_card.dart';
import '../overview/overview_controller.dart';
import '../overview/overview_models.dart';

/// Analiz → İşbirliği: açtığın PR'ların sonucu (kendi repon / başkasının reposu ayrı) ve
/// kod incelemeleri. Az sayıda değer olduğu için grafik yerine tablo (docs/metrikler.md).
class CollaborationView extends StatelessWidget {
  const CollaborationView({super.key, required this.controller});

  final OverviewController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller.collaboration;
        final Widget body;
        if (c == null) {
          body = controller.error != null
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(controller.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  TextButton(onPressed: controller.load, child: const Text('Tekrar dene')),
                ])
              : const SkeletonList(heights: [180]);
        } else {
          body = MetricCard(title: 'İşbirliği', section: c, body: _details(context, c), notes: _notes);
        }
        return ListView(padding: tabPadding, children: [
          Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: contentMaxWidth(context)), child: body)),
        ]);
      },
    );
  }

  /// Yönteme ait açıklamalar: kartta yer kaplamasın diye "Nasıl hesaplandı?" içinde.
  static const _notes = [
    "Kendi repona açtığın PR'ları çoğunlukla kendin merge edersin; bu yüzden oranı yüksek görünür.",
    "Başkalarının repolarındaki commit'ler yalnız GitHub'ın katkı listesindeki repoların varsayılan "
        "dalından gelir; başka dala atılıp birleştirilmemiş ya da ortak yazar olduğun commit'ler sayılmaz.",
    "Aylık grafikte PR'ın ayı merge edildiği aydır. Soluk çubuklarda medyan tek PR'a dayanabilir. "
        "Aylar ve yıllar UTC'ye göredir (GitHub öyle verir).",
  ];

  /// "%67" ya da "-"; süre 48 saatten kısaysa saat, değilse gün (ondalık virgül).
  static String rate(Object? r) => r == null ? '-' : '%${((r as num) * 100).round()}';

  static String duration(Object? hours) {
    if (hours == null) return '-';
    final h = (hours as num).toDouble();
    return h < 48 ? '${h.round()} saat' : '${(h / 24).toStringAsFixed(1).replaceAll('.', ',')} gün';
  }

  static const _ownColor = Color(0xFF3987E5); // kategorik 1 (mavi)
  static const _othersColor = Color(0xFFD95926); // kategorik 2 (turuncu)

  /// "Katkı dengesi" (docs/metrikler.md): commit ve PR'ların kendi / başkalarının repoları
  /// arasındaki dağılımı. Yalnız sayılar; renk tek başına anlam taşımaz, sayılar yazıyla da var.
  static List<Widget> _balance(BuildContext context, MetricSection c) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    Map<String, dynamic>? read(String k) => (c.raw[k] as Map?)?.cast<String, dynamic>();
    final rows = [('Commit', read('balance_commits')), ('PR', read('balance_prs'))]
        .where((r) => r.$2 != null && ((r.$2!['own'] as int) + (r.$2!['others'] as int)) > 0)
        .toList();
    if (rows.isEmpty) return const [];
    Widget bar(String name, Map<String, dynamic> b) {
      final own = b['own'] as int, others = b['others'] as int;
      final share = '%${(((b['others_share'] as num?) ?? 0) * 100).round()}';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('$name: kendi $own · başkası $others (başkası $share)'),
          const SizedBox(height: 4),
          Tooltip(
            message: '$name · kendi repoların $own · başkalarının repoları $others',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 12,
                child: Row(children: [
                  if (own > 0) Expanded(flex: own, child: Container(color: _ownColor)),
                  if (own > 0 && others > 0) SizedBox(width: 2, child: ColoredBox(color: theme.colorScheme.surface)),
                  if (others > 0) Expanded(flex: others, child: Container(color: _othersColor)),
                ]),
              ),
            ),
          ),
        ]),
      );
    }
    Widget key(Color color, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: muted)),
        ]);
    return [
      const SizedBox(height: 16),
      Text('Katkı dengesi', style: theme.textTheme.titleSmall),
      for (final (name, b) in rows) bar(name, b!),
      Wrap(spacing: 16, runSpacing: 4, children: [
        key(_ownColor, 'Kendi repoların'),
        key(_othersColor, 'Başkalarının repoları'),
      ]),
      const SizedBox(height: 4),
      Text('Payın yüksek ya da düşük olması iyi ya da kötü değildir.', style: muted),
    ];
  }

  /// "Aylık merge süresi" (docs/metrikler.md): son 12 ay, medyan; boş ay boşluk, az PR'lı ay soluk.
  static List<Widget> _monthly(BuildContext context, MetricSection c) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final months = (c.raw['monthly'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (months.every((m) => (m['merged'] as int? ?? 0) == 0)) return const [];
    // Çubuk yüksekliği dakika: bir saatten kısa medyanlar da görünsün. Merge yoksa 0 (boşluk).
    final minutes = [for (final m in months) (((m['median_merge_hours'] as num?) ?? 0) * 60).round()];
    String label(int i) {
      final parts = (months[i]['month'] as String).split('-');
      return '${monthShortTr[int.parse(parts[1]) - 1]} ${parts[0]}';
    }
    final group = c.raw['monthly_group'] == 'others' ? "başkalarının repolarına açtığın PR'lar" : "tüm PR'ların";
    return [
      const SizedBox(height: 16),
      Text('Aylık merge süresi (medyan)', style: theme.textTheme.titleSmall),
      Text('Son 12 ay, $group', style: muted),
      const SizedBox(height: 8),
      BarChart(
        values: minutes,
        colorFor: (i) => (months[i]['merged'] as int) < 3 ? ChartColors.bar.withValues(alpha: 0.4) : ChartColors.bar,
        labelFor: (i) => i == months.length - 1 ? 'bu ay' : (i % 3 == 0 ? label(i).split(' ').first : null),
        tooltipFor: (i, _) {
          final n = months[i]['merged'] as int;
          return n == 0 ? '${label(i)} · merge yok' : '${label(i)} · $n PR · medyan ${duration(months[i]['median_merge_hours'])}';
        },
      ),
      const SizedBox(height: 4),
      Text("Boş ay: merge yok. Soluk çubuk: 3'ten az PR.", style: muted),
    ];
  }

  Widget _details(BuildContext context, MetricSection c) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final total = (c.raw['total'] as Map).cast<String, dynamic>();
    final own = (c.raw['own'] as Map).cast<String, dynamic>();
    final others = (c.raw['others'] as Map).cast<String, dynamic>();
    final years = (c.raw['years'] as List).cast<Map<String, dynamic>>();

    Widget tile(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: theme.textTheme.headlineSmall),
            Text(label, style: muted),
          ]),
        );
    TableRow row(List<String> cells, {bool header = false}) => TableRow(children: [
          for (final (i, s) in cells.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(s,
                  textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                  style: header ? muted : (i == 0 ? null : const TextStyle(fontWeight: FontWeight.w600))),
            ),
        ]);
    final columns = {0: const FlexColumnWidth(2), 1: const FlexColumnWidth(1.3), 2: const FlexColumnWidth(1.3)};

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        tile('Açılan PR', '${total['opened']}'),
        tile('Merge edilen', '${total['merged']}'),
        tile('Kod incelemesi', '${c.raw['reviews_total']}'),
      ]),
      const SizedBox(height: 16),
      Table(columnWidths: columns, children: [
        row(['', 'Başkasının reposu', 'Kendi repon'], header: true),
        row(['Açılan', '${others['opened']}', '${own['opened']}']),
        row(['Merge edilen', '${others['merged']}', '${own['merged']}']),
        row(['Merge edilmeden kapatılan', '${others['closed_unmerged']}', '${own['closed_unmerged']}']),
        row(['Hâlâ açık', '${others['still_open']}', '${own['still_open']}']),
        row(['Merge oranı', rate(others['merge_rate']), rate(own['merge_rate'])]),
        row(['Merge süresi (medyan)', duration(others['median_merge_hours']), duration(own['median_merge_hours'])]),
      ]),
      const SizedBox(height: 6),
      Text('İşbirliğini asıl başkasının reposu sütunu gösterir.', style: muted),
      ..._balance(context, c),
      if (c.sufficiency != Sufficiency.none) ..._monthly(context, c),
      if (years.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Yıl yıl', style: theme.textTheme.titleSmall),
        Table(columnWidths: columns, children: [
          row(['Yıl', 'Açılan PR', 'İnceleme'], header: true),
          for (final y in years.reversed) row(['${y['year']}', '${y['prs']}', '${y['reviews']}']),
        ]),
        const SizedBox(height: 4),
        Text('Bu yıl ${c.raw['reviews_this_year']} kod incelemesi.',
            style: muted),
      ],
      const SizedBox(height: 8),
    ]);
  }
}

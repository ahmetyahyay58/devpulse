import 'package:flutter/material.dart';

import '../ui/empty_state.dart';
import '../ui/motion.dart';
import '../ui/theme_settings.dart';

import '../ai/ai_features.dart';
import 'overview_models.dart';

/// Veri yeterliliği rozeti: her ekranda aynı çip, ikon + yazı (renk tek başına anlam taşımaz).
/// - Normal: dolu zemin.
/// - Düşük güven: kesik çizgili kenar (amber durum rengi).
/// - Yeterli veri yok: içi boş, düz kenar. Bir hata değildir; kırmızı değil gri gösterilir.
class SufficiencyBadge extends StatelessWidget {
  const SufficiencyBadge(this.sufficiency, {super.key});
  final Sufficiency sufficiency;

  static const amber = Color(0xFFFAB219);

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final (icon, color) = switch (sufficiency) {
      Sufficiency.normal => (Icons.check_circle, successColor(context)),
      Sufficiency.low => (Icons.warning_amber_rounded, amber),
      Sufficiency.none => (Icons.info_outline, muted),
    };
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        // Yazı nötr renkte; anlamı ikon + kelime + çip biçimi birlikte taşır.
        Text(sufficiency.label, style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
      ]),
    );
    return switch (sufficiency) {
      Sufficiency.normal => DecoratedBox(
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
          child: content,
        ),
      Sufficiency.low => CustomPaint(painter: _DashedPillPainter(amber.withValues(alpha: 0.8)), child: content),
      Sufficiency.none => DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: muted.withValues(alpha: 0.6)),
            borderRadius: BorderRadius.circular(99),
          ),
          child: content,
        ),
    };
  }
}

/// Kesik çizgili hap kenarı (Flutter'da hazır kesik kenar yok).
class _DashedPillPainter extends CustomPainter {
  _DashedPillPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.6), Radius.circular(size.height / 2));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter old) => old.color != color;
}

/// Bir metrik kartı: başlık, rozet, öne çıkan sayı, şablon özet, grafik/sayılar, altta tek satırda
/// "Nasıl hesaplandı?" ve "Neden?".
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.title,
    required this.section,
    this.body,
    this.whyId,
    this.headline,
    this.notes = const [],
  });

  final String title;
  final MetricSection section;
  final Widget? body; // veri yetersizse gösterilmez
  final String? whyId; // "Neden?" düğmesinin hazır sorusu (AI katmanı); yoksa düğme yok
  final (String value, String label)? headline; // öne çıkan tek sayı; veri yetersizse gösterilmez
  final List<String> notes; // yönteme ait uzun açıklamalar: "Nasıl hesaplandı?" içinde

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enough = section.sufficiency != Sufficiency.none;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              SufficiencyBadge(section.sufficiency),
            ]),
            const SizedBox(height: 12),
            // Veri yetersizse grafiğin yerinde kısa nabız + kesik çizgi; açıklama sunucunun cümlesi.
            if (!enough) ...[
              const Center(child: EmptyIllustration(kind: EmptyKind.partial, width: 160, height: 70)),
              const SizedBox(height: 12),
            ],
            if (enough && headline != null) ...[
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    headline!.$1,
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.1),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      headline!.$2,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text(section.summary),
            if (enough && body != null) ...[const SizedBox(height: 16), body!],
            const SizedBox(height: 4),
            HowSection(
              how: section.how,
              notes: enough ? notes : const [],
              footer: 'Dayanak: ${section.basis} · Güven: ${section.sufficiency.label}',
              whyId: whyId,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartın altındaki tek satır: solda "Nasıl hesaplandı?" (altında açılır), sağda "Neden?".
class HowSection extends StatefulWidget {
  const HowSection({super.key, required this.how, this.notes = const [], this.footer, this.whyId});
  final String how;
  final List<String> notes;
  final String? footer;
  final String? whyId;

  @override
  State<HowSection> createState() => _HowSectionState();
}

class _HowSectionState extends State<HowSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final ms = Motion.of(context, 300);
    final details = _details(theme, muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            Semantics(
              expanded: _open,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  foregroundColor: theme.colorScheme.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _open = !_open),
                icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
                label: const Text('Nasıl hesaplandı?'),
              ),
            ),
            if (widget.whyId != null) WhyButton(questionId: widget.whyId!),
          ],
        ),
        // AnimatedSize sıfır süreyle çalışmaz: animasyonlar azaltılmışsa doğrudan açılır.
        if (ms == Duration.zero)
          details
        else
          AnimatedSize(duration: ms, curve: Motion.out, alignment: Alignment.topCenter, child: details),
      ],
    );
  }

  Widget _details(ThemeData theme, TextStyle? muted) => !_open
      ? const SizedBox(width: double.infinity)
      : Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.how, style: theme.textTheme.bodySmall),
              for (final n in widget.notes) ...[
                const SizedBox(height: 6),
                Text(n, style: theme.textTheme.bodySmall),
              ],
              if (widget.footer != null) ...[const SizedBox(height: 6), Text(widget.footer!, style: muted)],
            ],
          ),
        );
}

/// Küçük renkli simge kutusu (KPI kutuları). Süs: ekran okuyucu atlar.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(9)),
          child: Icon(icon, size: 18, color: color),
        ),
      );
}

/// Etiket + değer satırı.
class StatRow extends StatelessWidget {
  const StatRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

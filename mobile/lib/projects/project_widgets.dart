import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/theme_settings.dart';
import 'projects_models.dart';

/// Eksik kontrolün rengi (mercan). Yanında her zaman çarpı ya da "eksik" yazısı bulunur.
const missingColor = Color(0xFFEC835A);

/// Durum rozeti: renk + ikon + yazı (renk tek başına anlam taşımaz; durum skora girmez).
/// - Aktif: alev. Son 14 günde push varsa dolu, daha eskiyse yalnız çizgi.
/// - Durağan: mavi, duraklatma ikonu.
/// - Arşiv: gri kutu.
class StateChip extends StatelessWidget {
  const StateChip({super.key, required this.project});
  final Project project;

  static const flame = Color(0xFFD03A12); // beyaz yazıyla ~4.9:1

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final days = project.daysSincePush;
    final (icon, color, fill) = switch (project.state) {
      'aktif' when project.isHot => (Icons.local_fire_department, Colors.white, flame),
      'aktif' => (
        Icons.local_fire_department_outlined,
        dark ? const Color(0xFFFF9166) : const Color(0xFFB93410),
        Colors.transparent,
      ),
      'arsiv' => (Icons.inventory_2_outlined, theme.colorScheme.onSurfaceVariant, Colors.transparent),
      _ => (
        Icons.pause_circle_filled,
        dark ? const Color(0xFF8DBDFF) : const Color(0xFF1B5CB8),
        const Color(0xFF3987E5).withValues(alpha: dark ? 0.20 : 0.12),
      ),
    };
    return Tooltip(
      message: days == null ? project.stateLabel : '${project.stateLabel} · son push $days gün önce',
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: fill == Colors.transparent ? color.withValues(alpha: 0.6) : fill),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              project.stateLabel,
              style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Beş kontrolün küçük ikonları: var olan dolu zeminli yeşil, eksik olan boş ve çarpılı.
class CheckIcons extends StatelessWidget {
  const CheckIcons({super.key, required this.checks});
  final List<ProjectCheck> checks;

  static IconData iconFor(String key) => switch (key) {
    'readme' => Icons.article_outlined,
    'readme_content' => Icons.notes,
    'description' => Icons.short_text,
    'license' => Icons.balance,
    'topics' => Icons.sell_outlined,
    _ => Icons.check,
  };

  @override
  Widget build(BuildContext context) {
    final ok = successColor(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final c in checks)
          Tooltip(
            message: '${c.label}: ${c.statusLabel}',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 25,
                  height: 25,
                  decoration: BoxDecoration(
                    color: c.status == 'ok' ? ok.withValues(alpha: 0.16) : null,
                    border: c.status == 'ok'
                        ? null
                        : Border.all(color: c.status == 'missing' ? missingColor : muted.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(iconFor(c.key), size: 15, color: c.status == 'ok' ? ok : muted),
                ),
                if (c.status == 'missing')
                  const Positioned(right: -3, top: -3, child: Icon(Icons.cancel, size: 12, color: missingColor)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Son 12 haftanın küçük çubukları. Sayılar detay ekranında; burada yalnız biçim görünür.
class MiniBars extends StatelessWidget {
  const MiniBars({super.key, required this.values});
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final total = values.fold<int>(0, (a, b) => a + b);
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Son ${values.length} hafta: $total commit',
      child: CustomPaint(
        size: const Size(70, 24),
        painter: _MiniBarsPainter(values, scheme.primary, scheme.onSurfaceVariant.withValues(alpha: 0.35)),
      ),
    );
  }
}

class _MiniBarsPainter extends CustomPainter {
  _MiniBarsPainter(this.values, this.color, this.empty);
  final List<int> values;
  final Color color;
  final Color empty; // commit olmayan hafta: tabanda ince iz

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final top = values.reduce(math.max);
    final step = size.width / values.length;
    for (final (i, v) in values.indexed) {
      final h = v == 0 ? 2.0 : math.max(4.0, size.height * v / top);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(i * step, size.height - h, step - 2, h), const Radius.circular(1.5)),
        Paint()..color = v == 0 ? empty : color,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniBarsPainter old) => old.values != values || old.color != color || old.empty != empty;
}

/// Dil adı ve GitHub'daki rengi (github-linguist). Listede olmayan dil gri nokta alır.
class LanguageLabel extends StatelessWidget {
  const LanguageLabel(this.name, {super.key, this.style});
  final String name;
  final TextStyle? style;

  static const colors = {
    'Python': Color(0xFF3572A5),
    'TypeScript': Color(0xFF3178C6),
    'JavaScript': Color(0xFFF1E05A),
    'Dart': Color(0xFF00B4AB),
    'Go': Color(0xFF00ADD8),
    'Shell': Color(0xFF89E051),
    'HTML': Color(0xFFE34C26),
    'CSS': Color(0xFF663399),
    'C': Color(0xFF555555),
    'C++': Color(0xFFF34B7D),
    'C#': Color(0xFF178600),
    'Java': Color(0xFFB07219),
    'Kotlin': Color(0xFFA97BFF),
    'Swift': Color(0xFFF05138),
    'PHP': Color(0xFF4F5D95),
    'Ruby': Color(0xFF701516),
    'Rust': Color(0xFFDEA584),
    'Vue': Color(0xFF41B883),
    'Jupyter Notebook': Color(0xFFDA5B0B),
  };

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: colors[name] ?? Colors.grey,
          shape: BoxShape.circle,
          // İnce kenar: koyu renkler koyu temada, açık renkler açık temada kaybolmasın.
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3), width: 0.8),
        ),
      ),
      const SizedBox(width: 5),
      Flexible(child: Text(name, style: style, overflow: TextOverflow.ellipsis)),
    ],
  );
}

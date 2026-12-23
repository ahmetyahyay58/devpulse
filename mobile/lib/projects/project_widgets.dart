import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/language_logo.dart';
import '../ui/theme_settings.dart';
import 'projects_models.dart';

/// Eksik kontrolün rengi (kırmızı). Yanında her zaman çarpı ya da "eksik" yazısı bulunur.
const missingColor = Color(0xFFE5484D);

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

/// Kontrolün simgesi. Detayda köşesinde yeşil tik (var) ya da kırmızı çarpı (eksik) taşır
/// ([badge]); listede yalnız tamamlananlar, işaretsiz görünür.
class CheckTile extends StatelessWidget {
  const CheckTile({super.key, required this.check, this.size = 25, this.badge = false});
  final ProjectCheck check;
  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final (color, mark) = switch (check.status) {
      'ok' => (successColor(context), Icons.check_circle),
      'missing' => (missingColor, Icons.cancel),
      _ => (muted, Icons.help),
    };
    return Tooltip(
      message: '${check.label}: ${check.statusLabel}',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(size * 0.28),
            ),
            child: Icon(CheckIcons.iconFor(check.key), size: size * 0.6, color: color),
          ),
          if (badge)
            Positioned(
              right: -5,
              top: -5,
              // Kart zemini renginde halka: işaret simgenin üstünde seçilsin.
              child: DecoratedBox(
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, shape: BoxShape.circle),
                child: Padding(padding: const EdgeInsets.all(1), child: Icon(mark, size: 15, color: color)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Listedeki kart: yalnız tamamlanan kontrollerin yeşil simgeleri (eksik sayısı yazıyla durur,
/// hangileri olduğu detayda). Hiçbiri tamam değilse boş.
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
  Widget build(BuildContext context) => Wrap(
    spacing: 5,
    runSpacing: 5,
    children: [for (final c in checks) if (c.status == 'ok') CheckTile(check: c)],
  );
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

/// Dil adı ve yanında logosu.
class LanguageLabel extends StatelessWidget {
  const LanguageLabel(this.name, {super.key, this.style});
  final String name;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      LanguageLogo(name, size: 14),
      const SizedBox(width: 5),
      Flexible(child: Text(name, style: style, overflow: TextOverflow.ellipsis)),
    ],
  );
}

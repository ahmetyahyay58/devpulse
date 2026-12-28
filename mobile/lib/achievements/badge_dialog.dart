import 'package:flutter/material.dart';

import '../ui/motion.dart';
import '../ui/theme_settings.dart';
import 'badge_art.dart';

/// Rozet ayrıntısını ekranın ortasında kutu olarak açar. Kutu dokunulan rozetin ([context])
/// yerinden büyür; dışarı dokununca, geri tuşuyla ya da çarpıyla kapanır. [badges] verilirse
/// oklarla aralarında gezilir.
Future<void> showBadgeDetail(BuildContext context, Map<String, dynamic> badge, {List<Map<String, dynamic>>? badges}) {
  final screen = MediaQuery.sizeOf(context);
  final box = context.findRenderObject() as RenderBox?;
  final from = box != null && box.hasSize
      ? box.localToGlobal(box.size.center(Offset.zero))
      : screen.center(Offset.zero);
  final origin = Alignment(from.dx / screen.width * 2 - 1, from.dy / screen.height * 2 - 1);
  final list = badges ?? [badge];
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black.withValues(alpha: 0.7),
    transitionDuration: Motion.of(context, 270),
    pageBuilder: (_, _, _) => BadgeDialog(badges: list, initial: list.indexOf(badge).clamp(0, list.length - 1)),
    transitionBuilder: (_, animation, _, child) {
      final t = CurvedAnimation(parent: animation, curve: Motion.out, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        // Kutu yolun ilk üçte birinde tam görünür olur: arkasındaki yazılar içinden okunmasın.
        opacity: CurvedAnimation(parent: animation, curve: const Interval(0, 0.35)),
        child: ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(t), alignment: origin, child: child),
      );
    },
  );
}

class BadgeDialog extends StatefulWidget {
  const BadgeDialog({super.key, required this.badges, this.initial = 0});
  final List<Map<String, dynamic>> badges;
  final int initial;

  @override
  State<BadgeDialog> createState() => _BadgeDialogState();
}

class _BadgeDialogState extends State<BadgeDialog> {
  late int _index = widget.initial;

  void _go(int step) => setState(() => _index = (_index + step) % widget.badges.length);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final badge = widget.badges[_index];
    final unlocked = badge['unlocked'] == true;
    final tier = tierLabels[badge['tier']];
    final tiers = (badge['tiers'] as List?)?.cast<int>();
    final stateColor = unlocked ? successColor(context) : scheme.onSurfaceVariant;
    return Dialog(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TiltBadge(key: ValueKey(_index), badge: badge),
                  const SizedBox(height: 16),
                  Text(
                    badge['name'] as String,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(unlocked ? Icons.check_rounded : Icons.lock_rounded, size: 16, color: stateColor),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          !unlocked ? 'Kilitli' : (tier == null ? 'Açıldı' : '${tier.$1} seviye'),
                          style: theme.textTheme.labelLarge?.copyWith(color: stateColor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(badge['description'] as String, style: muted, textAlign: TextAlign.center),
                  if (tiers != null || !unlocked) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    if (tiers != null) _TierTrack(badge: badge, tiers: tiers) else _Progress(badge: badge),
                  ],
                  if (widget.badges.length > 1) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'Önceki rozet',
                          onPressed: () => _go(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text('${_index + 1} / ${widget.badges.length}', style: theme.textTheme.bodySmall),
                        IconButton(
                          tooltip: 'Sonraki rozet',
                          onPressed: () => _go(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton(
                tooltip: 'Kapat',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kilitli, seviyesiz rozetin durumu: "9 / 30 gün" ve kalan.
class _Progress extends StatelessWidget {
  const _Progress({required this.badge});
  final Map<String, dynamic> badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final unit = specOf(badge).unit;
    if (isSecret(badge)) return Text('Koşulu, açılınca görünür.', style: muted);
    if (unit.isEmpty) return Text('Bir kez yapman yeter.', style: muted);
    final pct = unit == '%';
    final left = badgeRemaining(badge);
    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${pct ? '%' : ''}${badge['current']}',
                style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: pct ? ' / %${badge['target']}' : ' / ${badge['target']} $unit', style: muted),
            ],
          ),
        ),
        if (left != null && !pct) Text(left, style: theme.textTheme.labelLarge?.copyWith(color: changeColor(context))),
      ],
    );
  }
}

/// Bronz → gümüş → altın yolu: ulaşılan seviyeler metal renginde, aradaki çizgi ilerleme kadar dolu.
class _TierTrack extends StatelessWidget {
  const _TierTrack({required this.badge, required this.tiers});
  final Map<String, dynamic> badge;
  final List<int> tiers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = theme.colorScheme.surfaceContainerHighest;
    final current = badge['current'] as int;
    final unit = specOf(badge).unit;
    // İki seviye arasındaki çizginin doluluğu.
    double between(int i) => ((current - tiers[i]) / (tiers[i + 1] - tiers[i])).clamp(0, 1).toDouble();
    Widget line(double value) => Expanded(
      flex: 2,
      child: LinearProgressIndicator(value: value, minHeight: 3, color: changeColor(context), backgroundColor: track),
    );
    final left = badgeRemaining(badge);
    return Column(
      children: [
        Row(
          children: [
            const Spacer(),
            for (final (i, name) in tierOrder.indexed) ...[
              if (i > 0) line(between(i - 1)),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: current >= tiers[i] ? tierLabels[name]!.$2 : track,
                ),
              ),
            ],
            const Spacer(),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, name) in tierOrder.indexed)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      tierLabels[name]!.$1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: current >= tiers[i] ? null : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text('${tiers[i]} $unit', style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
                  ],
                ),
              ),
          ],
        ),
        if (left != null) ...[
          const SizedBox(height: 8),
          Text(left, style: theme.textTheme.labelLarge?.copyWith(color: changeColor(context))),
        ],
      ],
    );
  }
}

/// Parmakla eğilen büyük rozet; bırakınca düzelir. Açık rozetin üstünden bir kez ışık geçer.
class TiltBadge extends StatefulWidget {
  const TiltBadge({super.key, required this.badge, this.size = 168});
  final Map<String, dynamic> badge;
  final double size;

  @override
  State<TiltBadge> createState() => _TiltBadgeState();
}

class _TiltBadgeState extends State<TiltBadge> {
  Offset _tilt = Offset.zero; // -1..1: rozetin merkezine göre parmağın yeri
  bool _held = false;

  void _move(Offset local) => setState(() {
    final p = local / widget.size * 2 - const Offset(1, 1);
    _tilt = Offset(p.dx.clamp(-1, 1), p.dy.clamp(-1, 1));
    _held = true;
  });

  void _release() => setState(() {
    _tilt = Offset.zero;
    _held = false;
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onPanDown: (d) => _move(d.localPosition),
    onPanUpdate: (d) => _move(d.localPosition),
    onPanEnd: (_) => _release(),
    onPanCancel: _release,
    child: TweenAnimationBuilder<Offset>(
      tween: Tween(end: _tilt),
      duration: _held ? Duration.zero : Motion.of(context, 360),
      curve: Motion.out,
      builder: (_, t, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0016) // derinlik
          ..rotateY(t.dx * 0.4)
          ..rotateX(-t.dy * 0.4),
        child: child,
      ),
      child: OnEnter(
        ms: 800,
        delayMs: 200,
        builder: (_, t, child) => widget.badge['unlocked'] == true ? BadgeShine(progress: t, child: child!) : child!,
        child: BadgeArt(badge: widget.badge, size: widget.size),
      ),
    ),
  );
}

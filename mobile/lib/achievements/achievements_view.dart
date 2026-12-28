import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ui/responsive.dart';
import '../ui/motion.dart';

import '../ui/theme_settings.dart';

import '../ai/ai_features.dart';

import '../overview/metric_card.dart';
import '../overview/overview_controller.dart';
import '../overview/overview_models.dart';
import '../share/share_card.dart';
import '../year/year_summary_screen.dart';
import 'badge_art.dart';
import 'badge_dialog.dart';

/// Başarımlar: hedefine en yakın rozetler, bölümlere ayrılmış 29 rozet (bazıları seviyeli, ikisi
/// açılana kadar gizli) ve yıl kıyası.
/// Rozetler alışkanlığı ve proje bakımını tanır; ham commit sayısını ödüllendirmez.
class AchievementsView extends StatefulWidget {
  const AchievementsView({super.key, required this.controller, this.seenStore});

  final OverviewController controller;
  final BadgeSeenStore? seenStore; // yeni rozet kutlaması (cihazda); null: varsayılan depo

  @override
  State<AchievementsView> createState() => _AchievementsViewState();
}

class _AchievementsViewState extends State<AchievementsView> {
  late final BadgeSeenStore _seen = widget.seenStore ?? BadgeSeenStore();
  Object? _checked; // kutlama her yeni rozet verisi için bir kez denetlenir

  OverviewController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.addListener(_celebrateNew);
    _celebrateNew();
  }

  @override
  void dispose() {
    controller.removeListener(_celebrateNew);
    super.dispose();
  }

  Future<void> _celebrateNew() async {
    final a = controller.achievements;
    if (a == null || identical(a, _checked)) return;
    _checked = a;
    final fresh = await _seen.takeNew((a['badges'] as List).cast<Map<String, dynamic>>());
    if (fresh.isNotEmpty && mounted) await showBadgeCelebration(context, fresh);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final a = controller.achievements;
        final theme = Theme.of(context);
        final Widget body;
        if (a == null) {
          body = controller.error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(controller.error!, style: TextStyle(color: theme.colorScheme.error)),
                    TextButton(onPressed: controller.load, child: const Text('Tekrar dene')),
                  ],
                )
              : const SkeletonList(); // iskelet: rozet kartlarının taslağı
        } else {
          final badges = (a['badges'] as List).cast<Map<String, dynamic>>();
          final groups = groupBadges(badges);
          final all = [for (final g in groups.values) ...g]; // kutudaki oklar ekrandaki sırayı izler
          final closest = closestBadges(badges);
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${a['unlocked']} / ${badges.length} rozet açık',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (closest.isNotEmpty) ...[
                const SizedBox(height: 14),
                Rise(
                  child: _Closest(badges: closest, all: all),
                ),
              ],
              for (final (i, g) in groups.entries.indexed)
                Rise(
                  index: (i + 1).clamp(0, 6),
                  child: _Group(title: g.key.title, badges: g.value, all: all),
                ),
              const SizedBox(height: 12),
              Text(
                'Rozetler alışkanlığı ve proje bakımını tanır; commit sayısını ödüllendirmez.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              _YearCard(year: a['year'] as Map<String, dynamic>),
              const SizedBox(height: 12),
              // Yıllık özet: hikâye gibi kayan slaytlar (docs/metrikler.md "Yıllık özet").
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => YearSummaryScreen(
                      api: controller.api,
                      onShare: (ctx, s) => Navigator.of(ctx).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ShareCardScreen(api: controller.api, summary: s),
                        ),
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.auto_stories_outlined),
                label: Text('${(a['year'] as Map)['this_year']} yıllık özetini aç'),
              ),
            ],
          );
        }
        return ListView(
          padding: tabPadding,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Başarımlar', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    body,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "Az kaldı": hedefine en yakın üç rozet (seviyelide sıradaki seviye). Gece ve hafta sonu
/// rozetleri girmez: o saatlerde çalışmak hedef gösterilmez, rozet yalnız alışkanlığı betimler.
List<Map<String, dynamic>> closestBadges(List<Map<String, dynamic>> badges) {
  final open = [
    for (final b in badges)
      if (badgeRemaining(b) != null && specOf(b).unit != '%' && (b['current'] as int) > 0) b,
  ]..sort((a, b) => badgeProgress(b).compareTo(badgeProgress(a)));
  return open.take(3).toList();
}

/// Rozetleri bölümlerine ayırır; bölüm içinde sıra [badgeSpecs] sırasıdır. Boş bölüm gelmez.
Map<BadgeGroup, List<Map<String, dynamic>>> groupBadges(List<Map<String, dynamic>> badges) {
  final order = badgeSpecs.keys.toList();
  int rank(Map<String, dynamic> b) {
    final i = order.indexOf(b['key'] as String);
    return i < 0 ? order.length : i; // bilinmeyen anahtar ve kilitli gizli rozet sonda
  }

  final sorted = [...badges]..sort((a, b) => rank(a).compareTo(rank(b)));
  return {
    for (final g in BadgeGroup.values)
      if (sorted.any((b) => specOf(b).group == g))
        g: [
          for (final b in sorted)
            if (specOf(b).group == g) b,
        ],
  };
}

class _Closest extends StatelessWidget {
  const _Closest({required this.badges, required this.all});
  final List<Map<String, dynamic>> badges;
  final List<Map<String, dynamic>> all; // kutuda oklarla gezilecek liste

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text('Az kaldı', style: theme.textTheme.titleMedium),
          ),
          for (final (i, b) in badges.indexed) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            Builder(
              builder: (context) => InkWell(
                onTap: () => showBadgeDetail(context, b, badges: all),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 9, 10, 9),
                  child: Row(
                    children: [
                      BadgeArt(badge: b, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b['name'] as String, style: theme.textTheme.titleSmall),
                            Text(
                              badgeRemaining(b)!,
                              style: theme.textTheme.bodyMedium?.copyWith(color: changeColor(context)),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Bir bölüm: başlık, açık sayısı ve rozetler (telefonda üç, geniş ekranda altı sütun).
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.badges, required this.all});
  final String title;
  final List<Map<String, dynamic>> badges, all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cols = isWide(context) ? 6 : 3;
    final open = badges.where((b) => b['unlocked'] == true).length;
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              Text(
                '$open / ${badges.length}',
                semanticsLabel: '${badges.length} rozet, $open açık',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < badges.length; i += cols)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var k = 0; k < cols; k++)
                  Expanded(
                    child: i + k < badges.length ? BadgeTile(badge: badges[i + k], all: all) : const SizedBox(),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Tek rozet: kadran, ad ve tek kısa satır (kilitlide ilerleme, seviyelide seviye). Ayrıntısı
/// dokununca açılan kutudadır.
class BadgeTile extends StatelessWidget {
  const BadgeTile({super.key, required this.badge, required this.all});
  final Map<String, dynamic> badge;
  final List<Map<String, dynamic>> all;

  /// Adın altındaki satır; söyleyecek sayı yoksa null (tam dolu kadran zaten "açık" demektir).
  static String? subtitle(Map<String, dynamic> badge) {
    final tier = tierLabels[badge['tier']];
    if (tier != null) return tier.$1;
    final unit = specOf(badge).unit;
    if (badge['unlocked'] == true || unit.isEmpty) return null;
    return unit == '%' ? '%${badge['current']} / %${badge['target']}' : '${badge['current']} / ${badge['target']}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = badge['unlocked'] == true;
    final sub = subtitle(badge);
    return Pressable(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          showBadgeDetail(context, badge, badges: all);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
          child: Column(
            children: [
              BadgeArt(badge: badge, size: 84),
              const SizedBox(height: 8),
              Text(
                badge['name'] as String,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  height: 1.2,
                  color: unlocked ? null : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _YearCard extends StatelessWidget {
  const _YearCard({required this.year});
  final Map<String, dynamic> year;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = (year['stats'] as List).cast<Map<String, dynamic>>();
    final end = DateTime.parse(year['period_end'] as String);
    final period = '1 Oca - ${end.day} ${_monthShort[end.month - 1]}';
    final bold = const TextStyle(fontWeight: FontWeight.w600);

    String change(Object? pct) {
      if (pct is! int) return '-';
      if (pct == 0) return 'aynı';
      return pct > 0 ? '+%$pct' : '-%${-pct}';
    }

    TableRow row(List<String> cells, {TextStyle? style}) => TableRow(
      children: [
        for (var i = 0; i < cells.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(cells[i], textAlign: i == 0 ? TextAlign.start : TextAlign.end, style: style),
          ),
      ],
    );

    return MetricCard(
      title: 'Yıl kıyası',
      section: MetricSection.fromJson(year),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Her iki yıl için $period', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Table(
            columnWidths: const {0: FlexColumnWidth(2.2)},
            children: [
              row([
                '',
                '${year['last_year']}',
                '${year['this_year']}',
                'Değişim',
              ], style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              for (final s in stats)
                row([
                  s['label'] as String,
                  '${s['last_year']}',
                  '${s['this_year']}',
                  change(s['change_pct']),
                ], style: s == stats.first ? bold : null),
            ],
          ),
        ],
      ),
    );
  }
}

const _monthShort = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

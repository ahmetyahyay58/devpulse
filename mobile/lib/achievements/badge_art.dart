import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/motion.dart';
import '../ui/theme_settings.dart';

/// Rozet görselleri ("Kadran", 28 Ara): kenar bir ilerleme göstergesidir. Adet sayılan rozette
/// kenar hedef kadar parçaya bölünür (7 günlük seride 7, 12 ayda 12 parça) ve ilerledikçe dolar;
/// ortada tek bir simge ya da sayı durur. Hepsi kodla çizilir, görsel dosyası yoktur.

/// Başarımlar sayfasındaki bölümler (sıra ekrandaki sıradır).
enum BadgeGroup {
  time('Zaman ve seri'),
  code('Kod'),
  projects('Projeler'),
  together('Birlikte'),
  secret('Gizli');

  const BadgeGroup(this.title);
  final String title;
}

/// Bir rozetin görünümü: bölümü, simgesi, varsa ortadaki sayısı ve ilerlemesinin birimi.
class BadgeSpec {
  const BadgeSpec(this.group, this.icon, {this.number, this.unit = ''});
  final BadgeGroup group;
  final IconData icon;
  final String? number; // varsa büyük sayı ortada, simge küçük olarak altında
  final String unit; // "gün", "repo", "%"; boşsa koşul bir kez yapmakla tamamlanır
}

/// Backend'in gönderdiği anahtar → görünüm. Sıra, bölüm içindeki sıradır.
const badgeSpecs = <String, BadgeSpec>{
  'streak7': BadgeSpec(BadgeGroup.time, Icons.local_fire_department_rounded, number: '7', unit: 'gün'),
  'streak30': BadgeSpec(BadgeGroup.time, Icons.local_fire_department_rounded, number: '30', unit: 'gün'),
  'regular': BadgeSpec(BadgeGroup.time, Icons.event_available_rounded, unit: 'gün'),
  'twelve_months': BadgeSpec(BadgeGroup.time, Icons.event_available_rounded, number: '12', unit: 'ay'),
  'hours24': BadgeSpec(BadgeGroup.time, Icons.timer_rounded, number: '24', unit: 'saat'),
  'marathon': BadgeSpec(BadgeGroup.time, Icons.timer_rounded, unit: 'dk'),
  'comeback': BadgeSpec(BadgeGroup.time, Icons.replay_rounded),
  'night_owl': BadgeSpec(BadgeGroup.time, Icons.nights_stay_rounded, unit: '%'),
  'early_bird': BadgeSpec(BadgeGroup.time, Icons.wb_twilight_rounded, unit: 'commit'),
  'weekend': BadgeSpec(BadgeGroup.time, Icons.weekend_rounded, unit: '%'),
  'polyglot': BadgeSpec(BadgeGroup.code, Icons.translate_rounded, unit: 'dil'),
  'bug_hunter': BadgeSpec(BadgeGroup.code, Icons.bug_report_rounded, unit: 'commit'),
  'all_types': BadgeSpec(BadgeGroup.code, Icons.interests_rounded, unit: 'tür'),
  'tester': BadgeSpec(BadgeGroup.code, Icons.science_rounded, unit: 'repo'),
  'less_is_more': BadgeSpec(BadgeGroup.code, Icons.content_cut_rounded),
  'small_steps': BadgeSpec(BadgeGroup.code, Icons.stairs_rounded),
  'showcase': BadgeSpec(BadgeGroup.projects, Icons.diamond_rounded, unit: 'puan'),
  'docs': BadgeSpec(BadgeGroup.projects, Icons.menu_book_rounded, unit: 'repo'),
  'license': BadgeSpec(BadgeGroup.projects, Icons.balance_rounded, unit: 'repo'),
  'topics': BadgeSpec(BadgeGroup.projects, Icons.sell_rounded, unit: 'repo'),
  'automation': BadgeSpec(BadgeGroup.projects, Icons.precision_manufacturing_rounded),
  'container': BadgeSpec(BadgeGroup.projects, Icons.directions_boat_rounded),
  'long_haul': BadgeSpec(BadgeGroup.projects, Icons.hiking_rounded, unit: 'gün'),
  'fresh_start': BadgeSpec(BadgeGroup.projects, Icons.rocket_launch_rounded),
  'contributor': BadgeSpec(BadgeGroup.together, Icons.handshake_rounded),
  'first_merge': BadgeSpec(BadgeGroup.together, Icons.merge_rounded),
  'reviewer': BadgeSpec(BadgeGroup.together, Icons.visibility_rounded, unit: 'inceleme'),
  'new_year': BadgeSpec(BadgeGroup.secret, Icons.celebration_rounded),
  'leet': BadgeSpec(BadgeGroup.secret, Icons.terminal_rounded, number: '1337'),
};

const _secretSpec = BadgeSpec(BadgeGroup.secret, Icons.question_mark_rounded);
const _unknownSpec = BadgeSpec(BadgeGroup.code, Icons.emoji_events_rounded);

/// Gizli ve kilitli rozet: ne olduğu belli olmasın (sunucu da gerçek anahtarı göndermez).
bool isSecret(Map<String, dynamic> badge) => badge['hidden'] == true && badge['unlocked'] != true;

/// Rozetin görünümü. Gizli ve kilitliyse anahtara bakılmaz, hep "?"; bilinmeyen anahtar kupa olur.
BadgeSpec specOf(Map<String, dynamic> badge) =>
    isSecret(badge) ? _secretSpec : badgeSpecs[badge['key']] ?? _unknownSpec;

/// Seviye adı ve metal rengi. Renk tek başına anlam taşımaz: seviyenin adı da yazılır.
const tierLabels = {
  'bronz': ('Bronz', Color(0xFFC98650)),
  'gumus': ('Gümüş', Color(0xFFC9CED6)),
  'altin': ('Altın', Color(0xFFE6B93E)),
};
const tierOrder = ['bronz', 'gumus', 'altin'];

/// Hedefe oran (0..1). Seviyeli rozette sıradaki seviyeye göredir; en üst seviyede 1.
double badgeProgress(Map<String, dynamic> badge) {
  final target = badge['target'] as int? ?? 1, current = badge['current'] as int? ?? 0;
  if (badge['unlocked'] == true && badge['tiers'] == null) return 1;
  return target <= 0 ? 0 : (current / target).clamp(0, 1).toDouble();
}

/// Kenar kaç parça: adet sayılan ve hedefi 2-31 olan rozette hedef kadar, yoksa tek parça.
int badgeSegments(Map<String, dynamic> badge) {
  final target = badge['target'] as int? ?? 1;
  final countable = badge['tiers'] == null && specOf(badge).unit != '%';
  return countable && target >= 2 && target <= 31 ? target : 1;
}

/// "21 gün kaldı", "Gümüş için 15 gün"; tamamsa ya da bir kez yapmak yetiyorsa null.
String? badgeRemaining(Map<String, dynamic> badge) {
  final unit = specOf(badge).unit;
  final left = (badge['target'] as int) - (badge['current'] as int);
  if (isSecret(badge) || unit.isEmpty || left <= 0) return null;
  if (unit == '%') return '%${badge['current']}, hedef %${badge['target']}';
  if (badge['tiers'] != null) {
    final next = tierOrder.indexOf(badge['tier'] as String? ?? '') + 1;
    return next >= tierOrder.length ? null : '${tierLabels[tierOrder[next]]!.$1} için $left $unit';
  }
  return badge['unlocked'] == true ? null : '$left $unit kaldı';
}

class BadgeArt extends StatelessWidget {
  const BadgeArt({super.key, required this.badge, this.size = 64});
  final Map<String, dynamic> badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spec = specOf(badge);
    final unlocked = badge['unlocked'] == true;
    final metal = tierLabels[badge['tier']]?.$2;
    // Orta: açık rozette koyu disk ve beyaz (seviyelide metal renginde) simge; kilitlide soluk.
    final ink = !unlocked
        ? scheme.onSurfaceVariant.withValues(alpha: 0.65)
        : metal == null
        ? Colors.white
        : Color.lerp(metal, Colors.white, 0.45)!;
    final number = spec.number;
    return Semantics(
      image: true,
      label: '${badge['name']} rozeti${unlocked ? '' : ', kilitli'}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: DialPainter(
            segments: badgeSegments(badge),
            progress: isSecret(badge) ? 0 : badgeProgress(badge),
            fill: metal ?? changeColor(context),
            track: scheme.surfaceContainerHighest,
            disc: unlocked ? null : scheme.surfaceContainer,
            tier: tierOrder.indexOf(badge['tier'] as String? ?? '') + 1,
          ),
          child: Center(
            child: number == null
                ? Icon(spec.icon, size: size * 0.38, color: ink)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        number,
                        // Görselin parçası: yazı boyutu ayarıyla büyüyüp diskten taşmasın.
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: size * (number.length > 2 ? 0.23 : 0.36),
                          height: 1,
                          letterSpacing: -size * 0.012,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                      Icon(spec.icon, size: size * 0.16, color: ink),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Kadranın kenarı ve diski. Ölçüler 120 birimlik tuvale göredir, [size]'a orantılanır.
class DialPainter extends CustomPainter {
  const DialPainter({
    required this.segments,
    required this.progress,
    required this.fill,
    required this.track,
    required this.disc,
    required this.tier,
  });
  final int segments;
  final double progress; // 0..1
  final Color fill, track;
  final Color? disc; // null: açık rozetin koyu diski
  final int tier; // 0: seviyesiz; 1-3: alttaki yıldız sayısı

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    const c = Offset(60, 60);
    final rim = Rect.fromCircle(center: c, radius: 52);
    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    if (segments > 1) {
      final step = 2 * math.pi / segments;
      final gap = math.min(5 / 52, step * 0.3); // 5 birimlik boşluk; çok parçada daralır
      final done = (segments * progress).floor(); // tamamlanmayan adım dolu gösterilmez
      for (var i = 0; i < segments; i++) {
        canvas.drawArc(rim, -math.pi / 2 + i * step + gap / 2, step - gap, false, stroke(i < done ? fill : track));
      }
    } else {
      canvas.drawCircle(c, 52, stroke(track));
      if (progress > 0) canvas.drawArc(rim, -math.pi / 2, 2 * math.pi * progress, false, stroke(fill));
    }
    final face = Paint();
    if (disc != null) {
      face.color = disc!;
    } else {
      face.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF3B3F48), Color(0xFF1F2126)],
      ).createShader(Rect.fromCircle(center: c, radius: 43));
    }
    canvas.drawCircle(c, 43, face);
    if (tier > 0) _stars(canvas);
  }

  /// Seviye: altta küçük bir plakada 1, 2 ya da 3 yıldız.
  void _stars(Canvas canvas) {
    final plate = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(60, 109.5), width: 16.0 * tier + 8, height: 17),
      const Radius.circular(8.5),
    );
    canvas.drawRRect(plate, Paint()..color = const Color(0xFF15171B));
    canvas.drawRRect(
      plate,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    for (var i = 0; i < tier; i++) {
      final center = Offset(60 + (i - (tier - 1) / 2) * 15, 109.8);
      final star = Path();
      for (var k = 0; k < 10; k++) {
        final a = -math.pi / 2 + k * math.pi / 5, r = k.isEven ? 5.6 : 2.5;
        final p = center + Offset(math.cos(a), math.sin(a)) * r;
        k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(star..close(), Paint()..color = fill);
    }
  }

  @override
  bool shouldRepaint(DialPainter old) =>
      old.segments != segments ||
      old.progress != progress ||
      old.fill != fill ||
      old.track != track ||
      old.disc != disc ||
      old.tier != tier;
}

/// Görülen rozetler cihazda tutulur (yalnız anahtarlar; sunucuya gitmez). İlk açılışta mevcut açık
/// rozetler sessizce kaydedilir; sonradan açılanlar için bir kez kutlama gösterilir.
class BadgeSeenStore {
  static const _key = 'badges_seen';

  /// Yeni açılan rozetleri döner ve hepsini görüldü olarak kaydeder.
  Future<List<Map<String, dynamic>>> takeNew(List<Map<String, dynamic>> badges) async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getStringList(_key);
    final open = badges.where((b) => b['unlocked'] == true).toList();
    // Seviyeli rozette yeni seviye de yeni sayılır: anahtar + seviye.
    String id(Map<String, dynamic> b) => b['tier'] == null ? b['key'] as String : '${b['key']}:${b['tier']}';
    await prefs.setStringList(_key, {...?seen, for (final b in open) id(b)}.toList());
    if (seen == null) return const []; // ilk açılış: taban kaydı, kutlama yok
    return [
      for (final b in open)
        if (!seen.contains(id(b))) b,
    ];
  }
}

/// Yeni açılan rozet kutlaması (tek seferlik, ~1,6 sn): rozet yukarıdan yaylanarak düşer ve
/// küçük bir sallanmayla oturur, üstünden bir parlama geçer, konfeti bir kez patlar, yazılar
/// sırayla belirir. Birden çok rozet açıldıysa "Sıradaki" ile her biri kendi kutlamasıyla gelir.
/// Sürekli dönen bir şey yoktur; animasyonlar kapalıysa son hal anında gösterilir.
Future<void> showBadgeCelebration(BuildContext context, List<Map<String, dynamic>> fresh) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (_) => _Celebration(fresh: fresh),
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration({required this.fresh});
  final List<Map<String, dynamic>> fresh;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value == 0 && !_c.isAnimating) _play();
  }

  void _play() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1; // animasyon kapalı: son hal
      return;
    }
    HapticFeedback.mediumImpact(); // telefonda küçük bir titreşim (web'de etkisiz)
    _c.forward(from: 0);
  }

  void _next() {
    setState(() => _index++);
    _play();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badge = widget.fresh[_index];
    final last = _index == widget.fresh.length - 1;
    final tier = tierLabels[badge['tier']];
    final accent = tier?.$2 ?? changeColor(context);

    // Zaman dilimleri (0-1 arası, toplam 1,6 sn).
    final drop = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.45, curve: Curves.easeOutBack),
    );
    final wobble = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.3, 0.75, curve: Curves.easeOut),
    );
    final shine = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.45, 0.8, curve: Curves.easeInOut),
    );
    final burst = CurvedAnimation(parent: _c, curve: const Interval(0.3, 1));
    final glow = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.25, 1, curve: Motion.out),
    );
    Animation<double> textIn(double start) => CurvedAnimation(
      parent: _c,
      curve: Interval(start, math.min(start + 0.3, 1), curve: Motion.out),
    );

    // Yazılar: aşağıdan 10 px yükselerek belirir.
    Widget reveal(Animation<double> a, Widget child) => AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 10 * (1 - a.value)), child: c),
      ),
      child: child,
    );

    return Dialog(
      backgroundColor: theme.colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 260,
              height: 240,
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, child) {
                  // Düşüş: 60 px yukarıdan, %80 boydan; sallanma: söndükçe azalan küçük dönüş.
                  final d = drop.value;
                  final angle = math.sin(wobble.value * math.pi * 3) * 0.12 * (1 - wobble.value);
                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Arkada yumuşak bir hale (seviyenin ya da vurgunun rengi).
                      Opacity(
                        opacity: 0.55 * glow.value,
                        child: Container(
                          width: 150 + 40 * glow.value,
                          height: 150 + 40 * glow.value,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [accent.withValues(alpha: 0.8), accent.withValues(alpha: 0)],
                            ),
                          ),
                        ),
                      ),
                      CustomPaint(
                        size: const Size(260, 240),
                        painter: _ConfettiPainter(burst.value, seed: _index),
                      ),
                      Opacity(
                        opacity: (d * 2).clamp(0, 1),
                        child: Transform.translate(
                          offset: Offset(0, -60 * (1 - d)),
                          child: Transform.rotate(
                            angle: angle,
                            child: Transform.scale(
                              scale: 0.8 + 0.2 * d,
                              child: BadgeShine(progress: shine.value, child: child!),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
                child: BadgeArt(key: ValueKey(_index), badge: badge, size: 150),
              ),
            ),
            reveal(
              textIn(0.45),
              Text(
                tier == null ? 'Yeni rozet açıldı' : 'Yeni seviye: ${tier.$1}',
                style: theme.textTheme.labelLarge?.copyWith(color: accent),
              ),
            ),
            const SizedBox(height: 4),
            reveal(
              textIn(0.52),
              Text(badge['name'] as String, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 6),
            reveal(
              textIn(0.6),
              Text(
                badge['description'] as String,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            if (widget.fresh.length > 1) ...[
              const SizedBox(height: 10),
              Text('${_index + 1} / ${widget.fresh.length}', style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            reveal(
              textIn(0.68),
              FilledButton(
                onPressed: last ? () => Navigator.of(context).pop() : _next,
                child: Text(last ? 'Harika' : 'Sıradaki'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rozetin üstünden çapraz geçen parlama. Yalnız rozetin boyalı yerlerine düşer (srcATop):
/// kadranın parçaları arasındaki boşluklara taşmaz.
class BadgeShine extends StatelessWidget {
  const BadgeShine({super.key, required this.progress, required this.child});
  final double progress; // 0: başlamadı, 1: geçti
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return child;
    final x = -0.6 + 2.2 * progress; // bandın merkezi soldan sağa
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0),
        ],
        stops: [(x - 0.15).clamp(0, 1), x.clamp(0, 1), (x + 0.15).clamp(0, 1)],
      ).createShader(rect),
      child: child,
    );
  }
}

/// Tek seferlik konfeti: merkezden dışa savrulur, yerçekimiyle düşer, döner ve söner.
/// Rastgelelik sabit tohumla: her açılışta aynı, testlerde kararlı.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, {required int seed}) : _pieces = _make(seed);
  final double t;
  final List<_Piece> _pieces;

  static const _colors = [
    Color(0xFFFFD25A),
    Color(0xFFFF6FA8),
    Color(0xFF7FD4FF),
    Color(0xFF7FD49B),
    Color(0xFFB9A7FF),
    Color(0xFFFFB347),
  ];

  static List<_Piece> _make(int seed) {
    final r = math.Random(42 + seed);
    return [
      for (var i = 0; i < 36; i++)
        _Piece(
          angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.6, // çoğu yukarı ve yanlara
          speed: 110 + r.nextDouble() * 90,
          spin: (r.nextDouble() - 0.5) * 14,
          size: 5 + r.nextDouble() * 4,
          color: _colors[i % _colors.length],
          round: i % 3 == 0,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = Offset(size.width / 2, size.height / 2);
    final fade = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
    final e = 1 - (1 - t) * (1 - t); // ilk anda hızlı, sonra yavaşlar
    for (final p in _pieces) {
      final pos = c + Offset(math.cos(p.angle), math.sin(p.angle)) * p.speed * e + Offset(0, 160 * t * t);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * t);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

class _Piece {
  const _Piece({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });
  final double angle, speed, spin, size;
  final Color color;
  final bool round;
}

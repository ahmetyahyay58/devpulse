import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/empty_state.dart';
import '../ui/motion.dart';

/// İlk açılışta bir kez gösterilen üç sayfalık tanıtım: ne yapar, neyi ölçer ve ölçmez, veri
/// nerede durur. Görüldüğü bilgisi yalnız bu cihazda tutulur (aydınlatma metninde yazılı).
class OnboardingStore {
  static const prefKey = 'onboarding_seen';

  static Future<bool> seen() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(prefKey) ?? false;
    } catch (_) {
      return true; // depo yoksa tanıtımla engelleme
    }
  }

  static Future<void> markSeen() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(prefKey, true);
    } catch (_) {}
  }
}

class _Page {
  const _Page(this.title, this.body, this.art, {this.points = const []});
  final String title;
  final String body;
  final Widget art;
  final List<String> points;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static final _content = [
    const _Page(
      'GitHub nabzın',
      'Herkese açık GitHub verinden çalışma alışkanlıklarını ve projelerinin eksiklerini gösterir. '
          'Her sonuç, nasıl hesaplandığıyla gelir.',
      SizedBox(height: 90, width: 220, child: _PulseArt()),
    ),
    const _Page(
      'Neyi ölçer, neyi ölçmez',
      '',
      EmptyIllustration(kind: EmptyKind.partial, width: 200, height: 90),
      points: [
        'Ölçer: ne zaman ve ne sıklıkla çalıştığın, projelerindeki eksik belgeler.',
        'Ölçmez: üretkenlik ya da kod kalitesi. Commit sayısı yalnız alışkanlığı betimler.',
        'Veri azsa sonuç "Yeterli veri yok" ya da "Düşük güven" diye işaretlenir.',
      ],
    ),
    const _Page(
      'Verin nerede',
      'GitHub izni yalnız okuma (read:user). Hesaplanan sayılar sunucuda; CV bilgilerin ve tercihlerin '
          'yalnız bu telefonda. 90 gün giriş yapmazsan hesabın silinir; istediğin an verini indirebilir ya da '
          'silebilirsin. Ayrıntı: Aydınlatma metni.',
      Icon(Icons.lock_outline, size: 72),
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingStore.markSeen();
    widget.onDone();
  }

  void _next() {
    if (_index == _content.length - 1) {
      _finish();
    } else {
      // Animasyonlar kapalıysa süre sıfır olur; kaydırma sıfır süreyi kabul etmez: doğrudan geç.
      if (Motion.off(context)) {
        _pages.jumpToPage(_index + 1);
      } else {
        _pages.nextPage(duration: Motion.of(context, 380), curve: Motion.out);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _index == _content.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    for (final p in _content)
                      Center(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: IconTheme(
                                    data: IconThemeData(color: theme.colorScheme.primary),
                                    child: p.art,
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Rise(child: Text(p.title, style: theme.textTheme.headlineSmall)),
                                const SizedBox(height: 12),
                                if (p.body.isNotEmpty)
                                  Rise(
                                    index: 1,
                                    child: Text(p.body, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
                                  ),
                                for (final (i, t) in p.points.indexed)
                                  Rise(
                                    index: 1 + i,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('•  '),
                                          Expanded(child: Text(t, style: theme.textTheme.bodyLarge)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  TextButton(onPressed: _finish, child: const Text('Geç')),
                  const Spacer(),
                  // Sayfa noktaları: seçili olan uzar.
                  Semantics(
                    label: 'Sayfa ${_index + 1} / ${_content.length}',
                    child: Row(
                      children: [
                        for (var i = 0; i < _content.length; i++)
                          AnimatedContainer(
                            duration: Motion.of(context, 280),
                            curve: Motion.out,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _index ? 20 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _index ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  FilledButton(onPressed: _next, child: Text(last ? 'Başla' : 'İleri')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// İlk sayfanın çizimi: logodaki nabız çizgisi kendini çizer.
class _PulseArt extends StatelessWidget {
  const _PulseArt();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return OnEnter(
      ms: 1000,
      delayMs: 150,
      builder: (context, t, _) => CustomPaint(
        painter: PulsePainter(color: color, to: t, width: 3),
      ),
    );
  }
}

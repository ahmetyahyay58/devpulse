import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tema tercihi: Sistem (varsayılan, telefonun ayarını izler), Açık ya da Koyu.
/// Yalnız bu cihazda tutulur; sunucuya gitmez.
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final instance = ThemeController._();

  static const prefKey = 'theme_mode';
  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  /// Açılışta kayıtlı tercihi okur (yoksa Sistem).
  Future<void> load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(prefKey);
      _mode = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.system);
      notifyListeners();
    } catch (_) {} // depo yoksa varsayılan kalır
  }

  Future<void> set(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(prefKey, mode.name);
    } catch (_) {}
  }
}

/// Kömür paleti (renk stüdyosundan seçildi: DP-7d8594-f08a4b-101113-f6f6f7-ff8a4c-I40-K1).
/// Gri-mavi ana renk, nötr kömür zemin; canlı renk yalnız turuncu ikinci renkte ve alevde.
/// Temanın geri kalanı bunlardan türer. Logo kendi mor renginde kalır.
class Brand {
  static const slate = Color(0xFF7D8594); // ana renk: ışık, seçili sekme, "Pulse" yazısı
  static const slateFill = Color(0xFF6F7786); // dolu düğme: ana rengin beyaz yazıyla okunan koyusu (4,5:1)
  static const slateLight = Color(0xFFB6BBC6); // koyu zeminde birincil (okunur açık ton)
  static const ink = Color(0xFF101113); // koyu temanın zemini
  static const inkRaised = Color(0xFF1B1D21); // kart: zeminden bir adım açık
  static const paper = Color(0xFFF6F6F7); // açık temanın zemini

  /// "DevPulse" yazısındaki "Pulse" geçişi.
  static const gradient = LinearGradient(colors: [Color(0xFFC9CDD6), slate]);
  static const gradientOnLight = LinearGradient(colors: [slate, Color(0xFF5E6775)]);

  /// İkinci renk (turuncu): yalnız değişim ve vurgu noktalarında (haftalık fark, puan artışı).
  /// Durum rengi değildir; "tamam/var" için [successColor] kullanılır.
  static const orangeOnDark = Color(0xFFF08A4B);
  static const orangeOnLight = Color(0xFFBB5A0E); // beyaz zeminde ~4.6:1
}

/// Temaya göre değişim vurgusu (koyu zeminde açık, açık zeminde koyu turuncu).
Color changeColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Brand.orangeOnDark : Brand.orangeOnLight;

/// Uygulamanın iki teması; renkler Kömür paletinden ([Brand]) türer.
ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  var scheme = ColorScheme.fromSeed(
    seedColor: Brand.slate,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.neutral,
  );
  scheme = dark
      ? scheme.copyWith(
          primary: Brand.slateLight,
          onPrimary: Brand.inkRaised,
          secondaryContainer: const Color(0xFF555559), // AI şeridi, seçili düğme
          onSecondaryContainer: const Color(0xFFE4E8F0),
          onSurface: const Color(0xFFE4E8F0),
          onSurfaceVariant: const Color(0xFFBDC4D2),
          surface: Brand.ink,
          surfaceContainerLowest: const Color(0xFF0C0C0E),
          surfaceContainerLow: const Color(0xFF16171B),
          surfaceContainer: Brand.inkRaised,
          surfaceContainerHigh: const Color(0xFF222429),
          surfaceContainerHighest: const Color(0xFF2B2E33),
          outlineVariant: const Color(0xFF34363D),
        )
      : scheme.copyWith(
          primary: const Color(0xFF666F7D), // açık zeminde 4.5:1 üstü
          onPrimary: Colors.white,
          secondaryContainer: const Color(0xFFE4E4E9),
          onSecondaryContainer: const Color(0xFF181D26),
          onSurface: const Color(0xFF181D26),
          onSurfaceVariant: const Color(0xFF475061),
          surface: Brand.paper,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: const Color(0xFFEDEFF3),
          surfaceContainerHigh: const Color(0xFFE6E8EC),
          surfaceContainerHighest: const Color(0xFFDEE0E4),
          outlineVariant: const Color(0xFFDADCE0),
        );
  // Cam kart (Tema Laboratuvarı C2): yarı saydam zemin + ince gri kenar. Arkasındaki ışık
  // (AuroraBackground) hafifçe görünür. Bulanıklık filtresi yok: kaydırmada telefonu yorar.
  final cardColor = dark ? Brand.inkRaised.withValues(alpha: 0.62) : Colors.white.withValues(alpha: 0.72);
  final cardEdge = Brand.slateLight.withValues(alpha: dark ? 0.22 : 0.35);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: cardEdge),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF16171B) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Brand.slate.withValues(alpha: dark ? 0.35 : 0.16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.slateFill,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    // "Nasıl hesaplandı?" gibi açılır bölümler: uygulamanın hareket eğrisiyle açılır.
    expansionTileTheme: const ExpansionTileThemeData(
      expansionAnimationStyle: AnimationStyle(
        curve: Cubic(0.23, 1, 0.32, 1),
        duration: Duration(milliseconds: 380),
        reverseCurve: Curves.easeInCubic,
        reverseDuration: Duration(milliseconds: 220),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Brand.slateFill,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

/// Logodaki gibi "DevPulse": "Dev" düz, "Pulse" gri geçişli.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.style});
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? Theme.of(context).textTheme.headlineMedium)?.copyWith(fontWeight: FontWeight.w800);
    return Semantics(
      label: 'DevPulse',
      excludeSemantics: true,
      // Dar ekranda ve büyük yazı boyutunda taşmasın: sığmazsa orantılı küçülür.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Dev', style: base),
            ShaderMask(
              // Açık zeminde açık gri soluk kalır: aynı geçişin koyu hali.
              shaderCallback: (Theme.of(context).brightness == Brightness.dark ? Brand.gradient : Brand.gradientOnLight)
                  .createShader,
              blendMode: BlendMode.srcIn,
              child: Text('Pulse', style: base),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Tamam / var / bitti" yeşili: koyu zeminde açık, açık zeminde koyu ton (okunurluk).
Color successColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? const Color(0xFF4CD07D) : const Color(0xFF0B8A3A);

/// Profil'deki seçim: Sistem / Açık / Koyu.
class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key, required this.controller});
  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tema', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined),
                    label: Text('Sistem'),
                  ),
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Açık')),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Koyu')),
                ],
                selected: {controller.mode},
                showSelectedIcon: false,
                onSelectionChanged: (s) => controller.set(s.first),
              ),
              const SizedBox(height: 8),
              Text(
                'Sistem: telefonunun açık/koyu ayarını izler. Tercih yalnız bu cihazda tutulur.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

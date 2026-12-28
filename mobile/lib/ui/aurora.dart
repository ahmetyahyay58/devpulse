import 'package:flutter/material.dart';

import 'theme_settings.dart';

/// Ana ekranın arkasındaki hareketsiz, kısık gri ışık (Tema Laboratuvarı C2 "cam + arka ışık").
/// Yarı saydam kartlar bunun üstünde durur. Yalnız ana ekranda kullanılır: açılan sayfaların
/// zemini düz kalır (geçişte alttaki sayfa görünmesin).
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = Theme.of(context).colorScheme.surface;
    Color glow(Color c, double a) => c.withValues(alpha: dark ? a : a * 0.45);
    final light = DecoratedBox(
      decoration: BoxDecoration(color: base),
      child: DecoratedBox(
        // Üç yumuşak ışık: sol üstte gri, sağ ortada turuncu, altta gri. Hiçbiri hareket etmez.
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.75, -0.9),
            radius: 0.9,
            colors: [glow(Brand.slate, 0.136), Colors.transparent],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1.0, 0.0),
              radius: 0.7,
              colors: [glow(Brand.orangeOnDark, 0.04), Colors.transparent],
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.2, 1.1),
                radius: 0.9,
                colors: [glow(Brand.slate, 0.096), Colors.transparent],
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    // Işık ve içerik ayrı çizilir: içerik kayarken ya da hareket ederken ışık yeniden çizilmez.
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: light),
        RepaintBoundary(child: child),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'motion.dart';
import 'theme_settings.dart';

/// Uygulama açılırken (oturum ve sunucu beklenirken) görünen marka ekranı: Android'in açılış
/// ekranıyla aynı koyu zemin, ortada logo ve "DevPulse", altında nabız bekleme çizgisi.
/// Yapay bir bekleme süresi yok: hazır olunca hemen kapanır.
class BrandLoader extends StatelessWidget {
  const BrandLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.ink,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Image.asset('assets/brand/logo_mark.png', width: 104, height: 104, excludeFromSemantics: true),
            ),
            const SizedBox(height: 16),
            // Zemin hep koyu: yazı açık temada da açık renkte.
            const BrandWordmark(style: TextStyle(fontSize: 26, color: Color(0xFFECEBFF))),
            const SizedBox(height: 20),
            const PulseLoader(width: 96, height: 22, color: Brand.lavender),
          ],
        ),
      ),
    );
  }
}

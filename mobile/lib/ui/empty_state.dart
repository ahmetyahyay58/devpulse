import 'package:flutter/material.dart';

import 'motion.dart';

/// Boş ve yetersiz veri çizimleri: logodaki nabız çizgisinin hali veriyi anlatır.
/// - [EmptyKind.none]: hiç veri yok, nabız düz.
/// - [EmptyKind.partial]: veri az, kısa bir tepe ve kesik çizgiyle süren bekleyiş.
/// Çizim yalnız süstür; anlamı yanındaki yazı taşır (sunucunun kendi cümlesi, uydurma eşik yok).
enum EmptyKind { none, partial }

class EmptyIllustration extends StatelessWidget {
  const EmptyIllustration({super.key, required this.kind, this.width = 180, this.height = 84});
  final EmptyKind kind;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: OnEnter(
          ms: 900,
          delayMs: 150,
          builder: (context, t, _) => CustomPaint(
            painter: _EmptyPainter(
              kind: kind,
              progress: Curves.easeInOutCubic.transform(t),
              line: scheme.primary,
              frame: scheme.outlineVariant,
              muted: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyPainter extends CustomPainter {
  _EmptyPainter({
    required this.kind,
    required this.progress,
    required this.line,
    required this.frame,
    required this.muted,
  });
  final EmptyKind kind;
  final double progress;
  final Color line, frame, muted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Çerçeve: yuvarlak köşeli kart.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)).deflate(1),
      Paint()
        ..color = frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final y = h * 0.62;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (kind == EmptyKind.none) {
      // Boş takvim noktaları ve düz nabız.
      final dot = Paint()..color = frame;
      for (var r = 0; r < 3; r++) {
        for (var c = 0; c < 9; c++) {
          canvas.drawCircle(Offset(w * (0.14 + c * 0.09), h * (0.22 + r * 0.11)), 1.6, dot);
        }
      }
      canvas.drawLine(Offset(w * 0.1, y), Offset(w * (0.1 + 0.8 * progress), y), stroke);
      return;
    }
    // Kısa bir tepe (gelen az veri) ...
    final path = Path()
      ..moveTo(w * 0.1, y)
      ..lineTo(w * 0.33, y)
      ..lineTo(w * 0.37, h * 0.42)
      ..lineTo(w * 0.41, h * 0.78)
      ..lineTo(w * 0.45, h * 0.55)
      ..lineTo(w * 0.48, y);
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * progress), stroke);
    }
    // ... ve kesik çizgiyle süren bekleyiş (veri geldikçe dolacak kısım).
    final dash = Paint()
      ..color = muted.withValues(alpha: 0.6)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final end = w * 0.52 + (w * 0.38) * progress;
    for (var x = w * 0.52; x < end; x += 9) {
      canvas.drawLine(Offset(x, y), Offset((x + 3).clamp(0, end), y), dash);
    }
  }

  @override
  bool shouldRepaint(_EmptyPainter old) => old.progress != progress || old.line != line || old.kind != kind;
}

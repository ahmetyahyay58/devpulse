import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import '../ui/motion.dart';
import 'package:flutter/rendering.dart';

import '../achievements/badge_art.dart';
import '../ui/theme_settings.dart';
import '../api/api_client.dart';
import '../screens/file_saver.dart';
import '../ui/toast.dart';
import '../year/year_summary_screen.dart';

/// Paylaşılabilir kartın içeriği: yalnız kullanıcı adı ve toplu sayılar (docs/ozellikler.md).
/// Repo adı, commit mesajı, e-posta yok. Kart kullanıcı "Paylaş" diyene kadar telefondan çıkmaz.
class ShareCardData {
  const ShareCardData({
    required this.login,
    required this.year,
    required this.commits,
    required this.activeDays,
    required this.longestStreak,
    required this.topLanguage,
    required this.badges,
  });
  final String login;
  final int year;
  final int commits, activeDays, longestStreak;
  final String? topLanguage;
  final List<Map<String, dynamic>> badges; // yalnız açılmış rozetler (çizimleriyle gösterilir)

  factory ShareCardData.of(String login, YearSummary s, List<Map<String, dynamic>> badges) => ShareCardData(
    login: login,
    year: s.year,
    commits: s.commits,
    activeDays: s.activeDays,
    longestStreak: s.longestStreak,
    topLanguage: s.topLanguage,
    badges: badges,
  );
}

/// Kartın kendisi: sabit boyut (360×450). Resim olarak paylaşıldığı için temaya bağlı değil, kendi
/// sabit renkleriyle (kömür zemin, gri ve turuncu ışık) çizilir; açık temada da aynı görünür.
/// Günlük takvim gibi ayrıntı yok: yalnız kullanıcı adı ve yıllık toplu sayılar.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.data});
  final ShareCardData data;

  static const size = Size(360, 450);
  static const _ink = Color(0xFF101113);
  static const _text = Color(0xFFE4E8F0);
  static const _muted = Color(0xFFBDC4D2);
  static const _accent = Color(0xFFB6BBC6);

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _text, fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(label, style: const TextStyle(color: _muted, fontSize: 11.5)),
        ],
      ),
    );
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: const BoxDecoration(color: _ink),
          child: DecoratedBox(
            // Arka ışık: sol üstte gri, sağda turuncu (hareketsiz).
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.9, -1),
                radius: 1.1,
                colors: [Color(0x597D8594), Color(0x007D8594)],
              ),
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(1.1, 0.25),
                  radius: 0.8,
                  colors: [Color(0x24F08A4B), Color(0x00F08A4B)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset('assets/brand/logo_mark.png', width: 28, height: 28),
                        ),
                        const SizedBox(width: 8),
                        const Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: 'Dev', style: TextStyle(color: _text)),
                              TextSpan(text: 'Pulse', style: TextStyle(color: _accent)),
                            ],
                          ),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Text('${data.year}', style: const TextStyle(color: _muted, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      data.login,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _text, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    // Büyük sayı: yılın commit'i.
                    Text(
                      '${data.commits}',
                      style: const TextStyle(color: _text, fontSize: 52, fontWeight: FontWeight.w800, height: 1),
                    ),
                    const Text('commit', style: TextStyle(color: _accent, fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        stat('${data.activeDays}', 'aktif gün'),
                        stat('${data.longestStreak} gün', 'en uzun seri'),
                        stat(data.topLanguage ?? '-', 'en çok dil'),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      data.badges.isEmpty ? 'Henüz açılan rozet yok' : 'Rozetler · ${data.badges.length} açık',
                      style: const TextStyle(color: _muted, fontSize: 11.5),
                    ),
                    const SizedBox(height: 8),
                    // Rozet çizimleri (en çok 6); yalnız açılmış olanlar.
                    // Kart hep koyu: rozetler de açık temada koyu tema renkleriyle çizilir.
                    Theme(
                      data: appTheme(Brightness.dark),
                      child: Row(
                        children: [
                          for (final b in data.badges.take(6))
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: BadgeArt(badge: b, size: 42),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Yalnız herkese açık GitHub verisi · DevPulse',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bir widget'ın görüntüsünü PNG baytlarına çevirir (RepaintBoundary üzerinden).
Future<List<int>> captureBoundary(GlobalKey key, {double pixelRatio = 3}) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Kart önizlemesi ve "Paylaş". [summary] verilmezse bu yılın özeti yüklenir.
class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, required this.api, this.summary, this.saveFile = shareFile});
  final ApiClient api;
  final YearSummary? summary;
  final FileSaver saveFile;

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  late final Future<ShareCardData> _data = _load();
  bool _busy = false;

  Future<ShareCardData> _load() async {
    final results = await Future.wait([
      widget.api.get('/me'),
      widget.api.get('/metrics/achievements'),
      if (widget.summary == null) widget.api.get('/metrics/year-summary'),
    ]);
    // Yalnız açılmış rozetler (kilitli gizli rozetler zaten "gizli-*" anahtarıyla gelir, burada yok).
    final badges = [
      for (final b in (results[1]['badges'] as List).cast<Map<String, dynamic>>())
        if (b['unlocked'] == true) b,
    ];
    final summary = widget.summary ?? YearSummary(results[2]);
    return ShareCardData.of(results[0]['login'] as String, summary, badges);
  }

  Future<void> _share(ShareCardData d) async {
    setState(() => _busy = true);
    try {
      // Logo yüklenmeden görüntü alınırsa boş çıkar: önce yüklensin.
      await precacheImage(
        const AssetImage('assets/brand/logo_mark.png'),
        context,
      ).timeout(const Duration(seconds: 3), onTimeout: () {});
      final bytes = await captureBoundary(_key);
      final name = 'devpulse-kart-${d.year}.png';
      await widget.saveFile(Uint8List.fromList(bytes), name);
      if (mounted) showToast(context, kIsWeb ? 'Kart indirildi: $name' : 'Kart hazır: $name');
    } catch (_) {
      if (mounted) showToast(context, 'Kart oluşturulamadı. Lütfen tekrar dene.', success: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Paylaşım kartı')),
      body: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('Kart için veri yüklenemedi.'));
          final d = snap.data;
          if (d == null) return const PageLoader();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Center(
              child: FittedBox(
                child: RepaintBoundary(key: _key, child: ShareCard(data: d)),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    'Kartta yalnız kullanıcı adın ve toplu sayılar var; repo adı, commit mesajı ve e-posta yok. '
                    'Sen paylaşana kadar telefonundan çıkmaz.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _share(d),
                    icon: const Icon(Icons.share_outlined),
                    label: Text(kIsWeb ? 'Görsel olarak indir' : 'Paylaş'),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

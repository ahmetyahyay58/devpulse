import 'package:flutter/material.dart';

import '../api/sync_api.dart';
import 'sync_controller.dart';

/// Selamlamanın altındaki ince senkron satırı: son senkronun zamanı ve yenile düğmesi; senkron
/// sürerken ilerleme, hata olursa sebep. Sayılar (repo, istek...) Profil'de: [SyncStats].
class SyncLine extends StatelessWidget {
  const SyncLine({super.key, required this.controller, required this.onStart, this.onOpen, this.stale = false, this.now});

  final SyncController controller;
  final VoidCallback onStart;
  final VoidCallback? onOpen; // senkron ekranını açar
  final bool stale; // ekranda cihazdaki kopya duruyor: zamanı ve sebebi StaleNote yazar, iki satır olmasın
  final DateTime? now; // testlerde sabit zaman

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => _line(context),
      );

  Widget _line(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final job = controller.job;

    if (job != null && job.isActive) return _running(theme, muted, job);
    if (stale) return const SizedBox.shrink();
    if (controller.loading) return _row(null, 'Son senkron soruluyor…', muted);

    final failed = job?.status == 'failed';
    final problem = controller.error ?? (failed ? 'Senkron başarısız: ${job!.error ?? 'bilinmeyen hata'}' : null);
    if (problem != null) {
      return _row(
        Icon(Icons.error_outline, size: 16, color: theme.colorScheme.error),
        problem,
        theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
        action: TextButton(onPressed: onStart, child: const Text('Tekrar dene')),
      );
    }
    if (job == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Henüz verin çekilmedi. İlk senkron hesabının büyüklüğüne göre birkaç saniye ile birkaç dakika '
            'arası sürer.', style: muted),
        const SizedBox(height: 8),
        FilledButton.icon(onPressed: onStart, icon: const Icon(Icons.sync), label: const Text('Verimi çek')),
      ]);
    }
    return _row(
      null,
      'Son senkron: ${syncTimeText(job.finishedAt, now ?? DateTime.now())}',
      muted,
      action: IconButton(
        onPressed: onStart,
        icon: const Icon(Icons.sync, size: 20),
        tooltip: 'Yeniden senkronla',
        color: theme.colorScheme.primary,
      ),
    );
  }

  Widget _row(Widget? icon, String text, TextStyle? style, {Widget? action}) => Row(children: [
        if (icon != null) ...[icon, const SizedBox(width: 6)],
        // Expanded: dar ekranda taşmak yerine alt satıra geçer.
        Expanded(child: Text(text, style: style)),
        ?action,
      ]);

  Widget _running(ThemeData theme, TextStyle? muted, SyncJob job) {
    final total = job.reposTotal;
    final step = total == null
        ? 'repo listesi alınıyor…'
        : job.reposDone < total
            ? '${job.reposDone} / $total repo'
            : 'katkı takvimi alınıyor…';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _row(null, 'Senkron sürüyor: $step', muted,
          action: onOpen == null ? null : TextButton(onPressed: onOpen, child: const Text('Ayrıntıları gör'))),
      LinearProgressIndicator(value: job.progress, minHeight: 3), // null: belirsiz (kayan) çubuk
    ]);
  }
}

/// Biten son senkronun sayıları (Profil'de).
class SyncStats extends StatelessWidget {
  const SyncStats({super.key, required this.job});
  final SyncJob job;

  @override
  Widget build(BuildContext context) {
    final unchanged = job.reposSkipped > 0 ? ' (${job.reposSkipped} değişmemiş)' : '';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Son senkron', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _Stat('Zaman', syncTimeText(job.finishedAt, DateTime.now())),
          _Stat('Repo', '${job.reposTotal ?? 0}$unchanged'),
          _Stat('Yeni commit', '${job.commitsInserted}'),
          _Stat('Katkı takvimi', '${job.calendarDays} gün'),
          _Stat('GitHub isteği', '${job.requestCount} · ${(job.totalDurationMs / 1000).toStringAsFixed(1)} sn'),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          // Büyük yazı boyutunda değer (ör. tarih) sığmazsa alt satıra kayar, taşmaz.
          Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

/// "bugün 13:06", "dün 09:40" ya da "21.12.2026 18:05". Backend UTC verir, yerel saat gösterilir.
/// Saatten sonra ek yok ("13:06'da" / "13:05'te" ayrımı).
String syncTimeText(DateTime? time, DateTime now) {
  if (time == null) return '-';
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final clock = '${two(t.hour)}:${two(t.minute)}';
  bool sameDay(DateTime d) => t.year == d.year && t.month == d.month && t.day == d.day;
  if (sameDay(now)) return 'bugün $clock';
  if (sameDay(DateTime(now.year, now.month, now.day - 1))) return 'dün $clock';
  return '${two(t.day)}.${two(t.month)}.${t.year} $clock';
}

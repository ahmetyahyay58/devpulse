import 'package:flutter/material.dart';

import '../overview/overview_models.dart';
import '../ui/motion.dart';

import '../ui/theme_settings.dart';
import '../ui/toast.dart';
import 'weekly_notifications.dart';

/// Genel Bakış'taki "Haftan ve serin" kartı: güncel seri (`/metrics/overview`, süreklilik), haftanın
/// yedi günü ve bu haftanın commit sayısı (`GET /metrics/weekly`). Yarım hafta, geçen haftanın aynı
/// günleriyle kıyaslanır; yüzde yok.
class WeekStreakCard extends StatelessWidget {
  const WeekStreakCard({super.key, required this.weekly, required this.continuity});
  final Map<String, dynamic> weekly;
  final MetricSection continuity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final now = (weekly['this_week'] as Map).cast<String, dynamic>();
    final last = (weekly['last_week'] as Map).cast<String, dynamic>();
    final streak = continuity.raw['current_streak'] as int? ?? 0;
    final longest = continuity.raw['longest_streak'] as int? ?? 0;
    // "Yeterli veri yok" ise sayı öne çıkarılmaz (docs/metrikler.md).
    final known = continuity.sufficiency != Sufficiency.none;
    final lit = known && streak > 0;
    final dark = theme.brightness == Brightness.dark;
    final flame = lit ? (dark ? const Color(0xFFFF8A4C) : const Color(0xFFD03A12)) : theme.colorScheme.onSurfaceVariant;
    final diff = (now['commits'] as num) - (last['commits'] as num);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(shape: BoxShape.circle, color: flame.withValues(alpha: 0.14)),
              child: Icon(lit ? Icons.local_fire_department : Icons.local_fire_department_outlined,
                  color: flame, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (lit)
                  CountUp(value: streak, suffix: ' gün',
                      style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
                      suffixStyle: theme.textTheme.titleMedium)
                else
                  Text(known ? 'Şu an serin yok' : 'Serin için henüz yeterli veri yok',
                      style: theme.textTheme.titleMedium),
                if (known && longest > 0)
                  Text(lit ? 'güncel seri, en uzunu $longest gün' : 'en uzunu $longest gün', style: muted),
              ]),
            ),
          ]),
          if (now['active_dates'] != null) ...[
            const SizedBox(height: 16),
            _WeekDays(
              start: DateTime.parse(now['start'] as String),
              end: DateTime.parse(now['end'] as String),
              active: {for (final d in now['active_dates'] as List) d as String},
            ),
          ],
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(diff > 0 ? Icons.trending_up : (diff < 0 ? Icons.trending_down : Icons.trending_flat),
                size: 20, color: changeColor(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: 'Bu hafta ${now['commits']} commit', style: theme.textTheme.titleSmall),
                TextSpan(text: ', geçen haftanın aynı günlerinde ${last['commits']}', style: muted),
              ])),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Pazartesi'den Pazar'a yedi daire: commit atılan gün dolu ve tikli, atılmayan boş, gelmeyen soluk.
/// Hafta cevaptaki tarihten kurulur (telefonun saatinden değil): cihazdaki kopya eski olabilir.
class _WeekDays extends StatelessWidget {
  const _WeekDays({required this.start, required this.end, required this.active});
  final DateTime start, end; // Pazartesi ve verinin son günü (bugün)
  final Set<String> active; // "2026-12-23"

  static const _short = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];
  static const _long = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget day(int i) {
      final date = DateTime(start.year, start.month, start.day + i);
      final on = active.contains(date.toIso8601String().substring(0, 10));
      final future = date.isAfter(end);
      final today = date == end;
      return Expanded(
        child: Semantics(
          label: '${_long[i]}: ${on ? 'commit var' : (future ? 'henüz gelmedi' : 'commit yok')}',
          excludeSemantics: true,
          child: Column(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? scheme.primary : (future ? null : scheme.onSurface.withValues(alpha: 0.08)),
                border: today && !on
                    ? Border.all(color: scheme.primary, width: 2)
                    : (future ? Border.all(color: scheme.onSurface.withValues(alpha: 0.12)) : null),
              ),
              child: on ? Icon(Icons.check, size: 18, color: scheme.onPrimary) : null,
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_short[i],
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: today ? scheme.onSurface : scheme.onSurfaceVariant,
                    fontWeight: today ? FontWeight.w700 : null,
                  )),
            ),
          ]),
        ),
      );
    }

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var i = 0; i < 7; i++) day(i)]);
  }
}

/// Profil'deki "Haftalık bildirim" anahtarı. Web'de ve Android dışında gösterilmez.
class WeeklyReminderTile extends StatefulWidget {
  const WeeklyReminderTile({super.key, required this.reminder});
  final WeeklyReminder reminder;

  @override
  State<WeeklyReminderTile> createState() => _WeeklyReminderTileState();
}

class _WeeklyReminderTileState extends State<WeeklyReminderTile> {
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.reminder.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    final ok = await widget.reminder.setEnabled(value);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _on = value;
    });
    if (value && !ok) {
      showToast(context, 'Bildirim açılamadı: izin verilmedi.', success: false);
    } else if (ok) {
      showToast(context, value ? 'Haftalık bildirim açıldı.' : 'Haftalık bildirim kapatıldı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.reminder.supported) return const SizedBox.shrink();
    return Card(
      margin: EdgeInsets.zero,
      child: SwitchListTile(
        secondary: const Icon(Icons.notifications_outlined),
        title: const Text('Haftalık bildirim'),
        subtitle: const Text('Pazartesi sabahı haftalık özet hatırlatması. Telefonda planlanır; içinde sayı yok.'),
        value: _on ?? false,
        onChanged: _on == null || _busy ? null : _toggle,
      ),
    );
  }
}

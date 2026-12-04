import 'package:flutter/material.dart';

import '../api/data_cache.dart';

/// Ekrandaki veri eskiyse küçük not: "Son güncelleme: 2 sa önce · sunucu uyanıyor…".
/// [since] null ise (veri taze) hiçbir şey çizilmez.
class StaleNote extends StatelessWidget {
  const StaleNote({super.key, required this.since, this.state = StaleState.waking, this.now});

  final DateTime? since;
  final StaleState state;
  final DateTime? now; // testlerde sabit zaman

  @override
  Widget build(BuildContext context) {
    if (since == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    final tail = switch (state) {
      StaleState.waking => 'sunucu uyanıyor…',
      StaleState.refreshing => 'yenileniyor…',
      StaleState.offline => 'sunucuya ulaşılamadı; aşağı çekerek yenile',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(state == StaleState.offline ? Icons.cloud_off : Icons.history, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Son güncelleme: ${agoText(since!, now ?? DateTime.now())} · $tail',
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

enum StaleState { waking, refreshing, offline }

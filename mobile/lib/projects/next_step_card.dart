import 'package:flutter/material.dart';

import '../ui/motion.dart';
import '../ui/theme_settings.dart';
import 'project_detail_screen.dart';
import 'project_widgets.dart';
import 'projects_controller.dart';
import 'projects_models.dart';

/// Genel Bakış'taki "Sıradaki işin": en çok puan kazandıracak tek eksik (docs/metrikler.md,
/// "Sıradaki işin"). Dokununca o projenin detayı açılır. Eksik yoksa kart hiç görünmez.
class NextStepCard extends StatelessWidget {
  const NextStepCard({super.key, required this.controller});
  final ProjectsController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final step = NextStep.of(controller.data?.projects ?? const []);
      if (step == null) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
      final p = step.project;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Rise(
          child: Pressable(
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    // Halka Projeler sekmesinden uçmasın: bu ekranda küçük halka yok.
                    builder: (_) => ProjectDetailScreen(project: p, owner: controller.owner, hero: false),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(CheckIcons.iconFor(step.check.key), color: theme.colorScheme.primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Sıradaki işin', style: muted),
                            // Dar ekranda ve büyük yazıda puan alt satıra geçer (taşmaz).
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('${step.check.label} ekle', style: theme.textTheme.titleMedium),
                                Text(
                                  '+${step.gain} puan',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: changeColor(context),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Text('${p.name} · skor ${p.score} → ${p.score! + step.gain}', style: muted),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

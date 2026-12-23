import 'package:flutter/material.dart';
import '../ui/responsive.dart';
import '../ui/motion.dart';
import '../ui/stale_note.dart';

import '../ai/ai_features.dart';
import '../overview/charts.dart';
import 'project_detail_screen.dart';
import 'project_widgets.dart';
import 'projects_controller.dart';
import 'projects_models.dart';

const _labels = {
  'readme': 'README',
  'readme_content': 'README içeriği',
  'description': 'Açıklama',
  'license': 'Lisans',
  'topics': 'Topic',
};

/// Projeler sekmesi: "Liste" (özet, puanlanan repolar en eksikli önce, puanlanmayanlar) ya da
/// "Kümeler" (gözetimsiz k-means; docs/metrikler.md "Repo kümeleri").
class ProjectsView extends StatefulWidget {
  const ProjectsView({super.key, required this.controller});

  final ProjectsController controller;

  @override
  State<ProjectsView> createState() => _ProjectsViewState();
}

class _ProjectsViewState extends State<ProjectsView> {
  bool _clusters = false;
  String? _state; // durum süzgeci: null = hepsi, yoksa aktif | durgun | arsiv
  Future<Map<String, dynamic>>? _clusterData;

  ProjectsController get controller => widget.controller;

  Widget _modeSwitch() => SegmentedButton<bool>(
    showSelectedIcon: false,
    segments: const [
      ButtonSegment(value: false, label: Text('Liste')),
      ButtonSegment(value: true, label: Text('Kümeler')),
    ],
    selected: {_clusters},
    onSelectionChanged: (s) => setState(() {
      _clusters = s.first;
      // Her açılışta yeniden ister: senkrondan sonra kümeler değişmiş olabilir.
      if (_clusters) _clusterData = controller.api.get('/projects/clusters');
    }),
  );

  /// Durum süzgeci: yalnız listede olan durumlar, kaç repo olduğuyla. Tek durum varsa gösterilmez.
  Widget _stateFilter(List<Project> all, String? selected) {
    const states = [('aktif', 'Aktif'), ('durgun', 'Durağan'), ('arsiv', 'Arşiv')];
    int count(String s) => all.where((p) => p.state == s).length;
    final present = states.where((s) => count(s.$1) > 0).toList();
    if (present.length < 2) return const SizedBox.shrink();
    Widget chip(String label, String? value) => ChoiceChip(
      label: Text(label),
      showCheckmark: false,
      selected: selected == value,
      onSelected: (_) => setState(() => _state = value),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Wrap(
        spacing: 6,
        children: [
          chip('Hepsi ${all.length}', null),
          for (final (key, label) in present) chip('$label ${count(key)}', key),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final data = controller.data;
        if (data == null) {
          if (controller.error != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(controller.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  TextButton(onPressed: controller.load, child: const Text('Tekrar dene')),
                ],
              ),
            );
          }
          return ListView(padding: tabPadding, children: const [SkeletonList(heights: [170, 92, 92, 92])]);
        }
        // Yenilemeden sonra seçili durumda repo kalmadıysa hepsi gösterilir.
        final state = data.projects.any((p) => p.state == _state) ? _state : null;
        final shown = data.projects.where((p) => state == null || p.state == state);
        final scored = shown.where((p) => p.scored).toList();
        final unscored = shown.where((p) => !p.scored).toList();
        return ListView(
          padding: tabPadding,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StaleNote(
                      since: controller.staleSince,
                      state: controller.loading
                          ? StaleState.refreshing
                          : (controller.offline ? StaleState.offline : StaleState.waking),
                    ),
                    _modeSwitch(),
                    const SizedBox(height: 12),
                    if (_clusters)
                      _ClustersSection(future: _clusterData!)
                    else ...[
                      Rise(child: _SummaryCard(data: data)),
                      _stateFilter(data.projects, state),
                      if (data.projects.isNotEmpty)
                        Text(
                          "Çubuklar: son 12 haftanın commit'leri. İkonlar: README, içeriği, açıklama, lisans, topic.",
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      // Proje kartları sırayla gelir (ilk 8'i kademeli, gerisi birlikte); geniş ekranda iki sütun.
                      const SizedBox(height: 8),
                      TwoColumns(
                        gap: 8,
                        children: [
                          for (final (i, p) in scored.indexed)
                            Rise(index: 1 + (i < 8 ? i : 8), child: _ProjectCard(project: p, owner: controller.owner)),
                        ],
                      ),
                      if (unscored.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text('Puanlanmayan repolar', style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          "Fork'lar ve katkı yaptığın başkasına ait repolar; vitrinleri senin elinde değil.",
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        for (final p in unscored) ...[const SizedBox(height: 8), _ProjectCard(project: p, owner: controller.owner)],
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});
  final ProjectsData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Proje sağlığı', style: theme.textTheme.titleLarge),
            const Align(
              alignment: Alignment.centerLeft,
              child: WhyButton(questionId: 'neden_proje'),
            ),
            Text(data.summary),
            if (data.scoredCount > 0) ...[
              const SizedBox(height: 12),
              // Her eksiğin kaç repoda olduğu: yazıyla (ör. "Lisans yok: 4/4 repo").
              for (final e in data.missingCounts.entries)
                if (e.value > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text('${_labels[e.key] ?? e.key} eksik')),
                        Text(
                          '${e.value}/${data.scoredCount} repo',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
            ],
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                title: Text('Nasıl hesaplandı?', style: theme.textTheme.bodySmall),
                children: [Text(data.how, style: theme.textTheme.bodySmall)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Listedeki repo kartı: ad, durum rozeti, dil, kontrol ikonları, haftalık çubuklar, skor halkası.
/// Skor yalnız halkada yazar. Dokununca detay.
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, this.owner});
  final Project project;
  final String? owner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final p = project;
    final missing = p.missing.length;
    final details = [
      '${p.commitCount} commit',
      if (p.scored) missing == 0 ? 'eksik yok' : '$missing eksik',
    ].join(' · ');

    // Basınca hafifçe küçülür.
    return Pressable(
      child: Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProjectDetailScreen(project: p, owner: owner))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ad tam satırı alır (dar ekranda kısalmasın); durum etiketi alt satırda.
                    Text(p.name, style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StateChip(project: p),
                        if (p.language != null) LanguageLabel(p.language!, style: muted),
                        Text(details, style: muted),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        if (p.scored) CheckIcons(checks: p.checks),
                        if (p.weeklyCommits.isNotEmpty) MiniBars(values: p.weeklyCommits),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (p.scored) ...[
                // Küçük halka: detaya geçerken büyüyüp detaydaki halkaya dönüşür (Hero).
                Hero(
                  tag: p, // proje nesnesinin kendisi: aynı adlı iki repo olsa da etiket çakışmaz
                  child: Material(
                    type: MaterialType.transparency,
                    child: ScoreRing(score: p.score ?? 0, size: 48, stroke: 5, compact: true),
                  ),
                ),
              ],
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

/// Kümeler görünümü: her küme bir kart (ad, repolar, ortanca değerler, en sık dil).
class _ClustersSection extends StatelessWidget {
  const _ClustersSection({required this.future});
  final Future<Map<String, dynamic>> future;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return FutureBuilder(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) return const Text('Kümeler yüklenemedi.');
        final d = snap.data;
        if (d == null) {
          return const PageLoader();
        }
        final clusters = (d['clusters'] as List).cast<Map<String, dynamic>>();
        String fmt(Object? v) => v == null ? '-' : (v as num).round().toString();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(d['summary'] as String, style: theme.textTheme.bodyMedium),
            if (d['sufficiency'] == 'dusuk')
              Text('Düşük güven: az repo olduğu için küme sayısı 2 sabit.', style: muted),
            for (final c in clusters)
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c['name'] as String, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Ortanca: ${fmt(c['median_commits'])} commit · son push ${fmt(c['median_days_since_push'])} gün önce'
                        ' · puan ${fmt(c['median_score'])}'
                        '${c['top_language'] == null ? '' : ' · en sık dil: ${c['top_language']}'}',
                        style: muted,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final r in (c['repos'] as List).cast<String>())
                            Chip(label: Text(r), visualDensity: VisualDensity.compact),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Nasıl hesaplandı?'),
              children: [Text(d['how'] as String, style: muted)],
            ),
          ],
        );
      },
    );
  }
}

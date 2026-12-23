/// GET /projects cevabının Dart karşılığı.
library;

class ProjectCheck {
  const ProjectCheck({required this.key, required this.label, required this.status, this.hint, this.weight = 0});
  final String key;
  final String label;
  final String status; // ok | missing | unknown
  final String? hint;
  final int weight; // skordaki ağırlığı (docs/metrikler.md)

  String get statusLabel => switch (status) {
    'ok' => 'var',
    'missing' => 'eksik',
    _ => 'bilinmiyor',
  };

  factory ProjectCheck.fromJson(Map<String, dynamic> j) => ProjectCheck(
    key: j['key'] as String,
    label: j['label'] as String,
    status: j['status'] as String,
    hint: j['hint'] as String?,
    weight: j['weight'] as int? ?? 0,
  );
}

/// Proje sağlığının gelişimi: ilk kayıttan bugüne (docs/metrikler.md "Gelişim").
class HealthTrend {
  const HealthTrend({required this.points, required this.closed, required this.opened, required this.summary});
  final List<(DateTime, int)> points; // (yerel gün, skor), eskiden yeniye
  final List<String> closed; // kapatılan eksikler
  final List<String> opened; // yeni eksikler
  final String summary;

  factory HealthTrend.fromJson(Map<String, dynamic> j) => HealthTrend(
    points: [
      for (final p in j['points'] as List)
        (DateTime.parse((p as Map)['day'] as String), (p['score'] as num).toInt()),
    ],
    closed: [for (final c in j['closed'] as List) c as String],
    opened: [for (final c in j['opened'] as List) c as String],
    summary: j['summary'] as String,
  );
}

class Project {
  const Project({
    required this.name,
    required this.language,
    required this.isPrivate,
    required this.isFork,
    required this.scored,
    required this.notScoredReason,
    required this.score,
    required this.checks,
    required this.daysSincePush,
    required this.commitCount,
    this.state = 'durgun',
    this.topics = const [],
    this.weeklyCommits = const [],
    this.suggestion,
    this.isOwner = true,
    this.trend,
  });

  final String name;
  final String? language;
  final bool isPrivate;
  final bool isFork;
  final bool scored;
  final String? notScoredReason;
  final int? score;
  final List<ProjectCheck> checks;
  final int? daysSincePush;
  final int commitCount;
  final String state; // aktif | durgun | arsiv (skora girmez)
  final List<String> topics;
  final List<int> weeklyCommits; // son 12 hafta, eskiden yeniye
  final String? suggestion; // "Şu eksikleri kapatırsan skor N puan artar: ..."
  final bool isOwner; // false: başkasının reposuna katkı
  final HealthTrend? trend; // yalnız puanlanan ve geçmiş kaydı olan repoda

  /// Durum etiketinin Türkçesi.
  String get stateLabel => switch (state) {
    'aktif' => 'Aktif',
    'arsiv' => 'Arşiv',
    _ => 'Durağan',
  };

  /// Son 14 günde push: rozetteki alev dolu görünür (yalnız görünüm; durum tanımını değiştirmez).
  bool get isHot => state == 'aktif' && daysSincePush != null && daysSincePush! <= 14;

  List<ProjectCheck> get missing => checks.where((c) => c.status == 'missing').toList();

  factory Project.fromJson(Map<String, dynamic> j) => Project(
    name: j['name'] as String,
    language: j['language'] as String?,
    isPrivate: j['is_private'] as bool,
    isFork: j['is_fork'] as bool,
    scored: j['scored'] as bool,
    notScoredReason: j['not_scored_reason'] as String?,
    score: j['score'] as int?,
    checks: [for (final c in j['checks'] as List) ProjectCheck.fromJson(c as Map<String, dynamic>)],
    daysSincePush: j['days_since_push'] as int?,
    commitCount: j['commit_count'] as int,
    state: j['state'] as String? ?? 'durgun',
    topics: [for (final t in j['topics'] as List? ?? const []) t as String],
    weeklyCommits: [for (final n in j['weekly_commits'] as List? ?? const []) n as int],
    suggestion: j['suggestion'] as String?,
    isOwner: j['is_owner'] as bool? ?? true,
    trend: j['trend'] == null ? null : HealthTrend.fromJson(j['trend'] as Map<String, dynamic>),
  );
}

/// "Sıradaki işin": tek başına kapatılınca skoru en çok artıran eksik (docs/metrikler.md).
/// Arşivli repo sayılmaz (GitHub'da salt okunur). Eşitlikte en son push alan repo öne geçer.
class NextStep {
  const NextStep(this.project, this.check, this.gain);
  final Project project;
  final ProjectCheck check;
  final int gain;

  static NextStep? of(List<Project> projects) {
    NextStep? best;
    for (final p in projects) {
      if (!p.scored || p.score == null || p.state == 'arsiv') continue;
      // Skorla aynı formül: ağırlıklar yalnız durumu bilinen kontroller üzerinden.
      var known = 0, earned = 0;
      for (final c in p.checks) {
        if (c.status != 'unknown') known += c.weight;
        if (c.status == 'ok') earned += c.weight;
      }
      if (known == 0) continue;
      for (final c in p.missing) {
        final gain = ((earned + c.weight) / known * 100).round() - (earned / known * 100).round();
        final better =
            best == null ||
            gain > best.gain ||
            (gain == best.gain && (p.daysSincePush ?? 1 << 30) < (best.project.daysSincePush ?? 1 << 30));
        if (gain > 0 && better) best = NextStep(p, c, gain);
      }
    }
    return best;
  }
}

/// Repoyu (ya da bir eksiği kapatacak sayfayı) GitHub'da açan adres. Repo adı sahibi olmadan
/// saklanır; adres yalnız kendi repolarında (sahip = giriş yapan kullanıcı) kurulabilir.
/// README ve lisans eksiği herkese açık repoda "Community Standards" sayfasına gider (orada
/// "Ekle" düğmeleri var); açıklama ve topic repo ana sayfasındaki "About" bölümünden düzenlenir.
String? githubUrl(String owner, Project p, [String? checkKey]) {
  if (!p.isOwner) return null;
  final home = 'https://github.com/$owner/${Uri.encodeComponent(p.name)}';
  final community = !p.isPrivate && const {'readme', 'readme_content', 'license'}.contains(checkKey);
  return community ? '$home/community' : home;
}

class ProjectsData {
  const ProjectsData({
    required this.projects,
    required this.scoredCount,
    required this.averageScore,
    required this.missingCounts,
    required this.summary,
    required this.how,
  });

  final List<Project> projects;
  final int scoredCount;
  final int? averageScore;
  final Map<String, int> missingCounts;
  final String summary;
  final String how;

  factory ProjectsData.fromJson(Map<String, dynamic> j) {
    final s = j['summary'] as Map<String, dynamic>;
    return ProjectsData(
      projects: [for (final p in j['projects'] as List) Project.fromJson(p as Map<String, dynamic>)],
      scoredCount: s['scored_count'] as int,
      averageScore: s['average_score'] as int?,
      missingCounts: (s['missing_counts'] as Map).cast<String, int>(),
      summary: s['summary'] as String,
      how: s['how'] as String,
    );
  }
}

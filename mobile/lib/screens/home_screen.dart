import '../ui/responsive.dart';
import '../ui/aurora.dart';
import '../ui/capsule_nav.dart';
import '../ui/motion.dart';
import '../ui/theme_settings.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../notify/weekly_widgets.dart';
import '../ai/ai_controller.dart';
import '../ai/ai_features.dart';
import '../ai/ai_widgets.dart';
import '../api/api_client.dart';
import '../api/data_cache.dart';
import '../ui/stale_note.dart';
import '../api/health_api.dart';
import '../api/sync_api.dart';
import '../auth/auth_service.dart';
import '../auth/session_store.dart';
import '../cv/cv_controller.dart';
import '../cv/cv_view.dart';
import '../overview/overview_controller.dart';
import '../achievements/achievements_view.dart';
import '../analysis/analysis_view.dart';
import '../overview/overview_section.dart';
import '../projects/next_step_card.dart';
import '../projects/projects_controller.dart';
import '../projects/projects_view.dart';
import '../sync/sync_line.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_screen.dart';
import 'account_screen.dart';
import 'health_card.dart';

/// Giriş sonrası ana ekran: alt gezinme çubuğuyla Genel Bakış ve Projeler sekmeleri.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.session,
    required this.api,
    required this.healthApi,
    required this.onLogout,
    this.auth,
    this.onDeleted,
    this.timezone,
    this.pollInterval = const Duration(milliseconds: 1500),
    this.syncOnOpen = false,
    this.syncStepDuration = const Duration(milliseconds: 800),
    this.cache,
    this.serverReady,
  });

  /// Son Genel Bakış ve Projeler verisinin cihazdaki kopyası (null: tutulmaz, ör. testler).
  final DataCache? cache;

  /// Verilirse sunucudan veri istemek için bu beklenir (uyuyan sunucu uyanırken ekran cihazdaki
  /// kopyayla açılır). null: sunucu hazır, hemen istenir.
  final Future<void>? serverReady;

  /// true: girişten hemen sonra; senkron başlar ve senkron ekranı açılır.
  final bool syncOnOpen;

  /// Senkron ekranında her aşamanın en az gösterilme süresi (testlerde sıfır).
  final Duration syncStepDuration;

  final Session session;
  final ApiClient api;
  final HealthApi healthApi;
  final VoidCallback onLogout;
  final AuthService? auth; // verilirse Hesap ekranı (veri silme) açılabilir
  final ValueChanged<Map<String, dynamic>>? onDeleted;
  final TimezoneProvider? timezone; // testlerde sabit saat dilimi vermek için
  final Duration pollInterval;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Denetleyicinin sahibi bu ekran: açılışta kurulur, kapanışta kapatılır.
  late final SyncController _sync = SyncController(
    api: SyncApi(widget.api),
    session: widget.session,
    onUnauthorized: _sessionExpired, // oturum süresi dolduysa giriş ekranına dön
    timezone: widget.timezone,
    pollInterval: widget.pollInterval,
  );

  late final OverviewController _overview =
      OverviewController(api: widget.api, onUnauthorized: widget.onLogout, cache: widget.cache);

  late final ProjectsController _projects = ProjectsController(
    api: widget.api,
    onUnauthorized: widget.onLogout,
    owner: widget.session.isDemo ? null : widget.session.login,
    cache: widget.cache,
  );

  // CV taslağı (düzenlemeler telefonda; docs/cv.md).
  late final CvController _cv = CvController(api: widget.api, onUnauthorized: widget.onLogout);

  // AI katmanı: onay durumu ve hazır sorular (yüklenemezse AI kartı görünmez).
  late final AiController _ai = AiController(api: widget.api)..loadPrefs();

  bool _wasRunning = false;
  String? _avatarUrl; // GitHub profil fotoğrafı (GET /me); yoksa simge gösterilir
  int _tab = 0; // 0: Genel Bakış, 1: Analiz, 2: Projeler, 3: Başarımlar, 4: CV
  // Sekme girişleri: sekme görünür olunca sayacı artar, içindeki animasyonlar yeniden oynar.
  // Kart girişleri sekmenin ilk açılışında (ve senkrondan sonra) oynar; sonraki geçişlerde yalnız
  // sayfa kayar: her geçişte yeniden oynamak telefonda takılma gibi görünüyordu.
  final List<int> _epochs = List.filled(5, 0);
  final List<int> _slides = List.filled(5, 0); // sayfa kayması: her geçişte
  final Set<int> _seen = {0};
  int _dir = 0; // son geçişin yönü: 1 sağdaki sekmeye, -1 soldakine

  // Genel Bakış kaydırması: selamlama küçülüp üst çubuğa yerleşir. ValueNotifier: her kaydırma
  // karesinde tüm ekranı değil yalnız başlığı yeniden çizer.
  final _overviewScroll = ScrollController();
  final _collapse = ValueNotifier<double>(0); // 0: büyük selamlama, 1: üst çubukta
  final _pull = ValueNotifier<RefreshIndicatorStatus?>(null); // aşağı çekerek yenileme durumu

  /// Aşağı çekince: verileri yeniden yükler (GitHub senkronu başlatmaz).
  Future<void> _refresh() => Future.wait([_overview.load(), _projects.load()]);

  void _selectTab(int i) => setState(() {
    _dir = i > _tab ? 1 : (i < _tab ? -1 : 0);
    if (i != _tab) _slides[i]++;
    _tab = i;
    if (_seen.add(i)) _epochs[i]++;
  });

  /// Yana kaydırma: sola kaydırınca sağdaki sekme, sağa kaydırınca soldaki. Uçlarda bir şey olmaz.
  void _swipeTab(int step) {
    final i = _tab + step;
    if (i < 0 || i >= _epochs.length) return;
    HapticFeedback.selectionClick(); // menüye dokunmadaki gibi küçük titreşim (web'de etkisiz)
    _selectTab(i);
  }

  @override
  void initState() {
    super.initState();
    // Cihazdaki son kopya hemen görünür; sunucudan gelen veri üzerine yazar.
    _overview.loadCached();
    _projects.loadCached();
    final ready = widget.serverReady;
    if (ready == null) {
      _loadFromServer();
    } else {
      ready.whenComplete(() {
        if (mounted) _loadFromServer();
      });
    }
    _sync.addListener(_reloadWhenSyncFinishes);
    _overviewScroll.addListener(() {
      if (_overviewScroll.hasClients) _collapse.value = (_overviewScroll.offset / 70).clamp(0.0, 1.0);
    });
    if (widget.syncOnOpen) {
      // İlk kare çizildikten sonra (Navigator hazır olunca) ekranı aç ve senkronu başlat.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openSyncScreen();
        _sync.loadAndStart();
      });
    }
  }

  /// Sunucudan ilk yükleme (sunucu hazır olunca).
  void _loadFromServer() {
    _overview.load();
    _projects.load();
    _cv.load();
    _ai.load();
    _loadAvatar();
    if (!widget.syncOnOpen) _loadSync();
  }

  /// Son senkronu sorar. Hiç senkron yapılmamışsa (ilk giriş) senkronu kendiliğinden
  /// başlatır ve senkron ekranını açar: veri olmadan diğer ekranlar boş kalırdı.
  Future<void> _loadSync() async {
    await _sync.load();
    final firstLogin = _sync.job == null && _sync.error == null && !_sync.expired;
    if (firstLogin && mounted) _startSync();
  }

  /// Profil fotoğrafı adresi. Alınamazsa sessizce simgede kalır (asıl ekranları etkilemez).
  Future<void> _loadAvatar() async {
    if (widget.auth == null) return;
    try {
      final me = await widget.api.get('/me');
      if (mounted) setState(() => _avatarUrl = me['avatar_url'] as String?);
    } catch (_) {}
  }

  /// Senkron "sürüyor"dan "bitti"ye geçince iki sekme de yeni veriyle yeniden yüklenir.
  void _reloadWhenSyncFinishes() {
    final running = _sync.isRunning;
    if (_wasRunning && !running && _sync.job?.status == 'done') {
      _overview
        ..markResync() // KPI'lar eski değerden yenisine sayar, farkı gösterir
        ..load();
      _projects.load();
      _cv.load();
      _loadAvatar(); // senkron profil fotoğrafını güncelleyebilir
      if (mounted) setState(() => _epochs[_tab]++); // yeni veriyle giriş animasyonu yeniden
    }
    _wasRunning = running;
  }

  /// Oturum süresi doldu: açıksa senkron ekranı kapanır (giriş ekranının üstünde kalmasın), çıkılır.
  void _sessionExpired() {
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onLogout();
  }

  /// Senkronu başlatır ve ilerlemeyi tam sayfada gösterir.
  void _startSync() {
    _sync.start();
    _openSyncScreen();
  }

  void _openSyncScreen() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SyncScreen(controller: _sync, stepDuration: widget.syncStepDuration),
    ),
  );

  @override
  void dispose() {
    _sync.removeListener(_reloadWhenSyncFinishes);
    _sync.dispose();
    _overview.dispose();
    _projects.dispose();
    _cv.dispose();
    _ai.dispose();
    _overviewScroll.dispose();
    _collapse.dispose();
    _pull.dispose();
    super.dispose();
  }

  // Sekmeler bir kez kurulur: sekme değişince beşi birden yeniden kurulmaz. Veri değişimini kendi
  // denetleyicilerinden dinlerler.
  late final List<Widget> _tabs = [
    Builder(builder: _overviewTab),
    AnalysisView(controller: _overview, api: widget.api),
    ProjectsView(controller: _projects),
    AchievementsView(controller: _overview),
    CvView(controller: _cv),
  ];

  @override
  Widget build(BuildContext context) {
    // Arka ışık yalnız bu ekranda; Scaffold ve üst çubuk saydam, kapsül menü içeriğin üstünde yüzer.
    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Row(children: [
            Flexible(child: BrandWordmark(style: Theme.of(context).appBarTheme.titleTextStyle)),
            // Genel Bakış'ta aşağı kaydırınca selamlama küçülüp buraya yerleşir.
            if (_tab == 0)
              Flexible(
                child: ValueListenableBuilder<double>(
                  valueListenable: _collapse,
                  builder: (context, k, _) => Opacity(
                    opacity: k,
                    child: Transform.translate(
                      offset: Offset(0, 6 * (1 - k)),
                      child: Text(
                        '  · Merhaba, ${widget.session.login}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          actions: [
            if (widget.auth != null)
              IconButton(
                tooltip: 'Profil',
                icon: ProfileAvatarIcon(url: _avatarUrl),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountScreen(
                      session: widget.session,
                      auth: widget.auth!,
                      onLogout: widget.onLogout,
                      onDeleted: widget.onDeleted ?? (_) {},
                      // Genel Bakış verisinden: rozet vitrini ve Model Laboratuvarı'ndaki kural/model payı
                      achievements: _overview.achievements,
                      bySource: (_overview.commitTypes?.raw['by_source'] as Map?)?.cast<String, int>(),
                      ai: _ai,
                      onResync: _startSync,
                      lastSync: _sync.job?.status == 'done' ? _sync.job : null,
                    ),
                  ),
                ),
              ),
            IconButton(tooltip: 'Çıkış yap', onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
          ],
        ),
        // IndexedStack: sekmeler bellekte kalır; sekme değişince kaydırma/veri kaybolmaz.
        floatingActionButton: AskFab(ai: _ai),
        // AiScope: sekmelerdeki "Neden?" düğmeleri AI denetleyicisini buradan bulur.
        body: AiScope(
          ai: _ai,
          child: _SwipeTabs(
            onSwipe: _swipeTab,
            child: IndexedStack(
              index: _tab,
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  EntranceScope(
                    epoch: _slides[i],
                    active: _tab == i,
                    child: _TabSlide(
                      dir: _dir,
                      child: EntranceScope(epoch: _epochs[i], active: _tab == i, child: _tabs[i]),
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: RepaintBoundary(child: CapsuleNavBar(
          selected: _tab,
          onSelect: _selectTab,
          items: const [
            CapsuleItem(Icons.insights, 'Genel Bakış'),
            CapsuleItem(Icons.query_stats, 'Analiz'),
            CapsuleItem(Icons.folder_outlined, 'Projeler'),
            CapsuleItem(Icons.emoji_events_outlined, 'Başarımlar'),
            CapsuleItem(Icons.description_outlined, 'CV'),
          ],
        )),
      ),
    );
  }

  Widget _overviewTab(BuildContext context) {
    final theme = Theme.of(context);
    // Aşağı çekerek yenileme: dönen halka yok; nabız çizgisi gerilir, bırakınca akar (_PullPulse).
    return RefreshIndicator.noSpinner(
      onRefresh: _refresh,
      onStatusChange: (s) => _pull.value = s,
      child: Center(
      child: SingleChildScrollView(
        controller: _overviewScroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: tabPadding,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
          child: RepaintBoundary(child: Column( // kaydırırken kartlar yeniden çizilmez, taşınır
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PullPulse(status: _pull),
              // Kaydırınca küçülür ve solar; üst çubukta küçüğü belirir.
              ValueListenableBuilder<double>(
                valueListenable: _collapse,
                builder: (context, k, child) => Opacity(
                  opacity: 1 - 0.85 * k,
                  child: Transform.scale(scale: 1 - 0.2 * k, alignment: Alignment.bottomLeft, child: child),
                ),
                child: Text('Merhaba, ${widget.session.login}', style: theme.textTheme.headlineSmall),
              ),
              const PulseSignature(), // logodaki nabız çizgisi kendini çizer
              if (widget.session.isDemo) ...[
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(label: Text('Demo kullanıcı · sentetik veri')),
                ),
              ],
              const SizedBox(height: 4),
              ListenableBuilder(
                listenable: _overview,
                builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SyncLine(
                    controller: _sync,
                    onStart: _startSync,
                    onOpen: _openSyncScreen,
                    stale: _overview.staleSince != null,
                  ),
                  if (_overview.staleSince != null) const SizedBox(height: 8),
                  StaleNote(
                    since: _overview.staleSince,
                    state: _overview.loading
                        ? StaleState.refreshing
                        : (_overview.offline ? StaleState.offline : StaleState.waking),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              AiTipLine(ai: _ai),
              Text('Genel Bakış', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              // "Haftan ve serin": Genel Bakış verisiyle birlikte yüklenir.
              ListenableBuilder(
                listenable: _overview,
                builder: (context, _) => _overview.weekly == null || _overview.overview == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Rise(
                          child: WeekStreakCard(
                            weekly: _overview.weekly!,
                            continuity: _overview.overview!.continuity,
                          ),
                        ),
                      ),
              ),
              NextStepCard(controller: _projects),
              OverviewSection(controller: _overview),
              const SizedBox(height: 12),
              Rise(index: 7, child: AiCommentCard(ai: _ai)),
              // Sunucu durumu kartı yalnız geliştirmede (debug derleme; testler de debug'da çalışır).
              // Yayın derlemesinde (APK, web) görünmez.
              if (kDebugMode) ...[const SizedBox(height: 24), HealthCard(api: widget.healthApi)],
            ],
          )),
        ),
      ),
      ),
    );
  }
}

/// Aşağı çekerek yenilemenin göstergesi: çekerken nabız çizgisinin yarısı, yeterince çekince
/// tamamı görünür; bırakınca nabız akar (yenileme sürdükçe). Bitince kapanır.
class _PullPulse extends StatelessWidget {
  const _PullPulse({required this.status});
  final ValueNotifier<RefreshIndicatorStatus?> status;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return ValueListenableBuilder<RefreshIndicatorStatus?>(
      valueListenable: status,
      builder: (context, s, _) {
        final open = s == RefreshIndicatorStatus.drag ||
            s == RefreshIndicatorStatus.armed ||
            s == RefreshIndicatorStatus.snap ||
            s == RefreshIndicatorStatus.refresh;
        final Widget child = switch (s) {
          RefreshIndicatorStatus.snap || RefreshIndicatorStatus.refresh =>
            PulseLoader(width: 160, height: 24, color: color),
          RefreshIndicatorStatus.armed => CustomPaint(painter: PulsePainter(color: color)),
          _ => CustomPaint(painter: PulsePainter(color: color.withValues(alpha: 0.6), to: 0.5)),
        };
        return AnimatedContainer(
          duration: Motion.of(context, 200),
          curve: Motion.out,
          height: open ? 32 : 0,
          alignment: Alignment.center,
          child: open ? SizedBox(width: 160, height: 24, child: child) : null,
        );
      },
    );
  }
}

/// Sekmeler arasında yana kaydırma. Parmak bırakılınca karar verilir: yeterince uzun (80 px) ya da
/// hızlı (600 px/sn) bir yatay kaydırma sekme değiştirir. Yalnız dokunmatik ve kalem: web'de fareyle
/// sürüklemek sekme değiştirmez. İçerideki yatay kaydırılan alanlar (ör. katkı takvimi) önceliklidir.
class _SwipeTabs extends StatefulWidget {
  const _SwipeTabs({required this.onSwipe, required this.child});
  final void Function(int step) onSwipe; // 1: sağdaki sekme, -1: soldaki
  final Widget child;

  @override
  State<_SwipeTabs> createState() => _SwipeTabsState();
}

class _SwipeTabsState extends State<_SwipeTabs> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus},
    onHorizontalDragStart: (_) => _dx = 0,
    onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
    onHorizontalDragEnd: (d) {
      final v = d.primaryVelocity ?? 0;
      if (_dx.abs() < 80 && v.abs() < 600) return;
      final dir = (v.abs() >= 600 ? v : _dx) < 0 ? 1 : -1; // parmak sola gidince sağdaki sekme
      widget.onSwipe(dir);
    },
    child: widget.child,
  );
}

/// Sekme girişi: yeni sekme, gidilen yönden 24 px kayarak ve belirerek gelir (yönsüzse yalnız belirir).
class _TabSlide extends StatelessWidget {
  const _TabSlide({required this.dir, required this.child});
  final int dir;
  final Widget child;

  @override
  Widget build(BuildContext context) => OnEnter(
    ms: 260,
    child: child,
    // Taşmayan eğri: sayfa hedefi geçip geri dönmez (yaylanma titreme gibi görünüyordu).
    builder: (context, t, child) => Opacity(
      opacity: seg(t, 0, 0.6),
      child: Transform.translate(offset: Offset(24.0 * dir * (1 - seg(t, 0, 1)), 0), child: child),
    ),
  );
}

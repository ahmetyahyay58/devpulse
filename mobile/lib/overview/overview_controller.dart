import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/data_cache.dart';
import 'overview_models.dart';

/// Genel Bakış ve Analiz → Metrikler verisini (metrikler + katkı takvimi) tek seferde yükler.
class OverviewController extends ChangeNotifier {
  OverviewController({required this.api, required this.onUnauthorized, this.cache});

  final ApiClient api;
  final VoidCallback onUnauthorized;
  final DataCache? cache; // null: cihazda kopya tutulmaz (testler)

  /// Ekrandaki veri eskiyse ne zamandan kaldığı (cihazdaki kopya ya da başarısız yenileme).
  /// null: veri sunucudan az önce geldi.
  DateTime? staleSince;
  bool offline = false; // son yenileme başarısız oldu (ekranda eski veri duruyor)
  bool _loadedOnce = false;
  DateTime? _lastLoaded;

  Overview? overview;
  CalendarData? calendar;
  MetricSection? anomalies; // olağan dışı yoğun günler
  MetricSection? commitTypes; // commit türleri dağılımı
  MetricSection? changePoints; // haftalık commit'te değişim noktaları
  MetricSection? technology; // diller, çeşitlilik, araçlar
  MetricSection? collaboration; // PR sonuçları ve kod incelemeleri
  Map<String, dynamic>? achievements; // rozetler + yıl kıyası
  Map<String, dynamic>? weekly; // bu hafta / geçen haftanın aynı günleri
  String? error;
  bool loading = false;
  bool _disposed = false;

  /// Senkrondan önceki KPI'lar: yalnız senkron sonrası yüklemede dolu olur ve KPI'lar eski değerden
  /// yenisine sayıp yanında farkı gösterir. Bellekte, bu oturumun ekranında; çıkışta denetleyiciyle
  /// birlikte gider (başka hesabın sayısıyla kıyaslanmaz). Sıradan yenilemede boşalır.
  Map<String, int>? previousKpi;
  Map<String, int>? _pendingPrevious;

  /// Senkron bitti, yeniden yüklenecek: şu anki KPI'ları kıyas için sakla.
  void markResync() => _pendingPrevious = overview == null ? null : Map.of(overview!.kpi);

  /// Son 12 haftanın haftalık commit sayıları (değişim noktası serisinden; eskiden yeniye). Yoksa boş.
  List<int> get weeklyCommits {
    final weeks = changePoints?.raw['weeks'] as List?;
    if (weeks == null) return const [];
    final all = [for (final w in weeks) ((w as Map)['commits'] as num).toInt()];
    return all.length <= 12 ? all : all.sublist(all.length - 12);
  }

  static const paths = [
    '/metrics/overview',
    '/metrics/calendar?days=210', // son 30 hafta
    '/metrics/anomalies',
    '/metrics/commit-types',
    '/metrics/change-points',
    '/metrics/technology',
    '/metrics/achievements',
    '/metrics/collaboration',
    '/metrics/weekly',
  ];

  void _apply(List<Map<String, dynamic>> results) {
    overview = Overview.fromJson(results[0]);
    calendar = CalendarData.fromJson(results[1]);
    anomalies = MetricSection.fromJson(results[2]);
    commitTypes = MetricSection.fromJson(results[3]);
    changePoints = MetricSection.fromJson(results[4]);
    technology = MetricSection.fromJson(results[5]);
    achievements = results[6];
    collaboration = MetricSection.fromJson(results[7]);
    weekly = results[8];
  }

  /// Cihazdaki son kopyayı gösterir (sunucu uyurken). Sunucudan veri geldiyse dokunmaz.
  Future<void> loadCached() async {
    final c = await cache?.read();
    final results = c?.all(paths);
    if (results == null || _loadedOnce) return;
    try {
      _apply(results);
      staleSince = c!.savedAt;
      _notify();
    } catch (_) {} // eski biçimde kayıt: yok say, sunucuyu bekle
  }

  Future<void> load() async {
    loading = true;
    error = null;
    previousKpi = _pendingPrevious;
    _pendingPrevious = null;
    _notify();
    try {
      // İstekler aynı anda gider; hepsi bitince devam edilir.
      final results = await Future.wait([for (final p in paths) api.get(p)]);
      _apply(results);
      _loadedOnce = true;
      staleSince = null;
      offline = false;
      _lastLoaded = DateTime.now();
      await cache?.write({for (final (i, p) in paths.indexed) p: results[i]});
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        onUnauthorized();
      } else {
        _fail(e.message);
      }
    } catch (_) {
      _fail('Genel Bakış yüklenemedi.');
    }
    loading = false;
    _notify();
  }

  /// Ekranda veri varsa (cihazdaki kopya ya da önceki yükleme) korunur, yalnız "eski veri" notu
  /// düşülür; hiç veri yoksa hata gösterilir.
  void _fail(String message) {
    if (overview == null) {
      error = message;
    } else {
      offline = true;
      staleSince ??= _lastLoaded;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

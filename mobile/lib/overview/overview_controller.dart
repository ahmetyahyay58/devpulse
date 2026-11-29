import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import 'overview_models.dart';

/// Genel Bakış ve Analiz → Metrikler verisini (metrikler + katkı takvimi) tek seferde yükler.
class OverviewController extends ChangeNotifier {
  OverviewController({required this.api, required this.onUnauthorized});

  final ApiClient api;
  final VoidCallback onUnauthorized;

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

  Future<void> load() async {
    loading = true;
    error = null;
    previousKpi = _pendingPrevious;
    _pendingPrevious = null;
    _notify();
    try {
      // İstekler aynı anda gider; hepsi bitince devam edilir.
      final results = await Future.wait([
        api.get('/metrics/overview'),
        api.get('/metrics/calendar?days=210'), // son 30 hafta
        api.get('/metrics/anomalies'),
        api.get('/metrics/commit-types'),
        api.get('/metrics/change-points'),
        api.get('/metrics/technology'),
        api.get('/metrics/achievements'),
        api.get('/metrics/collaboration'),
        api.get('/metrics/weekly'),
      ]);
      overview = Overview.fromJson(results[0]);
      calendar = CalendarData.fromJson(results[1]);
      anomalies = MetricSection.fromJson(results[2]);
      commitTypes = MetricSection.fromJson(results[3]);
      changePoints = MetricSection.fromJson(results[4]);
      technology = MetricSection.fromJson(results[5]);
      achievements = results[6];
      collaboration = MetricSection.fromJson(results[7]);
      weekly = results[8];
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        onUnauthorized();
      } else {
        error = e.message;
      }
    } catch (_) {
      error = 'Genel Bakış yüklenemedi.';
    }
    loading = false;
    _notify();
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

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/data_cache.dart';
import 'projects_models.dart';

/// Projeler sekmesinin verisini yükler.
class ProjectsController extends ChangeNotifier {
  ProjectsController({required this.api, required this.onUnauthorized, this.owner, this.cache});

  final ApiClient api;
  final VoidCallback onUnauthorized;

  /// GitHub kullanıcı adı: "GitHub'da aç/düzelt" bağlantıları için. Demo kullanıcıda null
  /// (sentetik repolar GitHub'da yok).
  final String? owner;
  final DataCache? cache; // null: cihazda kopya tutulmaz (testler)

  ProjectsData? data;
  String? error;
  DateTime? staleSince; // ekrandaki veri eskiyse ne zamandan (bkz. OverviewController)
  bool loading = false;
  bool offline = false; // son yenileme başarısız oldu (ekranda eski veri duruyor)
  bool _loadedOnce = false;
  DateTime? _lastLoaded;
  bool _disposed = false;

  static const path = '/projects';

  /// Cihazdaki son kopyayı gösterir (sunucu uyurken). Sunucudan veri geldiyse dokunmaz.
  Future<void> loadCached() async {
    final c = await cache?.read();
    final j = c?.entries[path];
    if (j == null || _loadedOnce) return;
    try {
      data = ProjectsData.fromJson(j);
      staleSince = c!.savedAt;
      _notify();
    } catch (_) {}
  }

  Future<void> load() async {
    error = null;
    loading = true;
    _notify();
    try {
      final j = await api.get(path);
      data = ProjectsData.fromJson(j);
      _loadedOnce = true;
      staleSince = null;
      offline = false;
      _lastLoaded = DateTime.now();
      await cache?.write({path: j});
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        onUnauthorized();
      } else {
        _fail(e.message);
      }
    } catch (_) {
      _fail('Projeler yüklenemedi.');
    }
    loading = false;
    _notify();
  }

  // Veri varsa korunur (eski diye işaretlenir); yoksa hata.
  void _fail(String message) {
    if (data == null) {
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

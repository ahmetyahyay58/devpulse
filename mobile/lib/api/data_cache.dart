import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Son yüklenen Genel Bakış ve Projeler cevapları, bu cihazda (shared_preferences).
///
/// Neden: ücretsiz bulut sunucusu boşta uyur, uyanması ~1 dk sürebilir. Kayıtlı oturumla açılışta
/// uygulama bu kopyayı hemen gösterir ("Son güncelleme: ..."), sunucu uyanınca yeniler.
/// Yalnız sunucudan zaten gelen hesaplanmış sayılar ve metinler saklanır; token saklanmaz.
/// Çıkışta ve hesap silinince silinir (AuthService.logout). Anahtar kullanıcıya göredir; başka
/// hesabın verisi gösterilmez.
class DataCache {
  DataCache(this.userId, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final int userId;
  final DateTime Function() _now;

  static const _prefix = 'data_cache_v1_';
  String get _key => '$_prefix$userId';

  /// Kayıtlı cevaplar (adres → JSON) ve kaydedilme zamanı. Yoksa ya da bozuksa null.
  Future<CachedData?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return CachedData(
        savedAt: DateTime.parse(j['saved_at'] as String),
        entries: (j['entries'] as Map).map((k, v) => MapEntry(k as String, v as Map<String, dynamic>)),
      );
    } catch (_) {
      await prefs.remove(_key); // bozuk kayıt: yok say
      return null;
    }
  }

  /// Verilen cevapları eskilerin üzerine yazar (diğer adresler korunur); zaman şimdi olur.
  Future<void> write(Map<String, Map<String, dynamic>> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final old = await read();
    await prefs.setString(
      _key,
      jsonEncode({
        'saved_at': _now().toIso8601String(),
        'entries': {...?old?.entries, ...entries},
      }),
    );
  }

  /// Bu cihazdaki tüm kullanıcıların kayıtlı verisi silinir (çıkış, hesap silme).
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
      await prefs.remove(k);
    }
  }
}

class CachedData {
  const CachedData({required this.savedAt, required this.entries});
  final DateTime savedAt;
  final Map<String, Map<String, dynamic>> entries;

  /// İstenen adreslerin hepsi kayıtlıysa onların cevapları (sırayla), değilse null.
  List<Map<String, dynamic>>? all(List<String> paths) =>
      paths.every(entries.containsKey) ? [for (final p in paths) entries[p]!] : null;
}

/// "Son güncelleme" yazısı: az önce, 5 dk önce, 3 sa önce, 2 gün önce.
String agoText(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inMinutes < 1) return 'az önce';
  if (d.inHours < 1) return '${d.inMinutes} dk önce';
  if (d.inDays < 1) return '${d.inHours} sa önce';
  return '${d.inDays} gün önce';
}

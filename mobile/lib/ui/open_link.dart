import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Dış bağlantıyı tarayıcıda (Android'de varsayılan tarayıcı ya da GitHub uygulaması) açar.
/// Testler bu değişkeni değiştirip açılan adresi yakalar.
Future<bool> Function(Uri uri) openExternal = (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// Açılamazsa kısa bir bildirim gösterir.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  bool ok;
  try {
    ok = await openExternal(Uri.parse(url));
  } catch (_) {
    ok = false;
  }
  if (!ok) messenger?.showSnackBar(const SnackBar(content: Text('Bağlantı açılamadı.')));
}

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../config/env.dart';

/// Monitoring error (Sentry) — opsional, aktif bila `SENTRY_DSN` diisi lewat
/// `--dart-define` / `env/*.json`. Tanpa DSN aplikasi berjalan seperti biasa.
///
/// Privasi: tanpa PII (sendDefaultPii = false); data permintaan HTTP dihapus,
/// query string pada breadcrumb dibuang (token, kode QR presensi), dan pengguna
/// hanya dikenali lewat id & peran.
class Monitoring {
  Monitoring._();

  static bool get aktif => Env.sentryDsn.isNotEmpty;

  static String _tanpaQuery(Object? url) =>
      '$url'.split('?').first.split('#').first;

  /// Jalankan aplikasi (dibungkus Sentry bila aktif agar galat Flutter & Dart tertangkap)
  static Future<void> jalankan(Future<void> Function() appRunner) async {
    if (!aktif) return appRunner();
    await SentryFlutter.init((o) {
      o.dsn = Env.sentryDsn;
      o.environment = Env.sentryEnvironment.isNotEmpty
          ? Env.sentryEnvironment
          : (kReleaseMode ? 'production' : 'development');
      o.sendDefaultPii = false;
      o.tracesSampleRate = 0;
      o.attachScreenshot = false;
      o.beforeSend = (event, hint) {
        event.request = null;
        return event;
      };
      o.beforeBreadcrumb = (b, hint) {
        if (b == null) return null;
        final data = b.data;
        if (data != null && data['url'] != null) {
          b.data = {...data, 'url': _tanpaQuery(data['url'])};
        }
        return b;
      };
    }, appRunner: appRunner);
  }

  /// Kenali pengguna setelah login (id & peran saja); null saat logout
  static void setPengguna({int? id, String? role}) {
    if (!aktif) return;
    Sentry.configureScope((scope) => scope.setUser(id == null
        ? null
        : SentryUser(id: '$id', data: {'role': role ?? 'peserta'})));
  }
}

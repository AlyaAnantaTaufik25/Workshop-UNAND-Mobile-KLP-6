import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:path_provider/path_provider.dart';

/// Cache lokal agar aplikasi tetap bisa dipakai saat sinyal buruk (mis. di dalam gedung saat presensi):
///  - respons GET penting (profil, katalog & "Workshop Saya", sertifikat, notifikasi, rekomendasi)
///    disimpan di Hive; bila server tak terjangkau, respons terakhir dipakai,
///  - PDF sertifikat disimpan utuh di perangkat sehingga tetap bisa dibuka tanpa internet.
/// Semua cache dihapus saat logout (data pribadi tidak tertinggal di perangkat).
class OfflineCache {
  OfflineCache._();

  static const _boxApi = 'cache_api';
  static const _boxPdf = 'cache_sertifikat_pdf';
  static Box<String>? _api;
  static Box<Uint8List>? _pdf;

  /// Waktu data cache yang sedang ditampilkan (null = data langsung dari server)
  static final ValueNotifier<DateTime?> offlineSejak = ValueNotifier<DateTime?>(null);

  /// Kode sertifikat yang PDF-nya tersimpan di perangkat
  static final ValueNotifier<Set<String>> pdfTersimpan = ValueNotifier<Set<String>>(const {});

  static bool get siap => _api != null;

  static Future<void> init() async {
    if (_api != null) return;
    try {
      // Web: Hive memakai IndexedDB (tanpa folder). Perangkat: folder data aplikasi.
      if (!kIsWeb) {
        final dir = await getApplicationSupportDirectory();
        Hive.init('${dir.path}/workshop_unand');
      }
      _api = await Hive.openBox<String>(_boxApi);
      _pdf = await Hive.openBox<Uint8List>(_boxPdf);
      pdfTersimpan.value = {for (final k in _pdf!.keys) k.toString()};
    } catch (e) {
      debugPrint('[OfflineCache] tidak tersedia: $e');
    }
  }

  /// Hanya GET yang aman & berguna untuk dibaca ulang saat offline
  static bool bolehDicache(RequestOptions o) {
    if (o.method.toUpperCase() != 'GET') return false;
    if (o.responseType == ResponseType.stream || o.responseType == ResponseType.bytes) return false;
    final p = o.path;
    if (p.contains('/stream') || p.endsWith('.pdf') || p.endsWith('.ics')) return false;
    return p == '/auth/me' ||
        p.startsWith('/workshops') ||
        p.startsWith('/registrations') ||
        p == '/certificates/my' ||
        p == '/notifications';
  }

  static String _kunci(RequestOptions o) {
    final q = o.queryParameters.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return q.isEmpty ? o.path : '${o.path}?${q.map((e) => '${e.key}=${e.value}').join('&')}';
  }

  static Future<void> simpan(RequestOptions o, dynamic body) async {
    final box = _api;
    if (box == null || body is! Map) return;
    try {
      await box.put(_kunci(o), jsonEncode({'t': DateTime.now().millisecondsSinceEpoch, 'b': body}));
    } catch (_) {/* cache bersifat pelengkap */}
  }

  /// (body, waktu simpan) atau null bila belum ada cache
  static (dynamic, DateTime)? ambil(RequestOptions o) {
    final raw = _api?.get(_kunci(o));
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return (j['b'], DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt()));
    } catch (_) {
      return null;
    }
  }

  // ───────────────────────── PDF sertifikat ─────────────────────────

  static Uint8List? pdf(String kode) => _pdf?.get(kode);

  static Future<void> simpanPdf(String kode, Uint8List bytes) async {
    final box = _pdf;
    if (box == null || kode.isEmpty) return;
    try {
      await box.put(kode, bytes);
      pdfTersimpan.value = {...pdfTersimpan.value, kode};
    } catch (_) {}
  }

  /// Logout: hapus seluruh data pribadi di perangkat
  static Future<void> bersihkan() async {
    try {
      await _api?.clear();
      await _pdf?.clear();
    } catch (_) {}
    pdfTersimpan.value = const {};
    offlineSejak.value = null;
  }
}

/// Interceptor Dio: simpan respons GET yang berhasil; saat jaringan gagal, layani dari cache.
class OfflineCacheInterceptor extends Interceptor {
  static bool _gangguanJaringan(DioException e) =>
      e.response == null &&
      const {
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.unknown,
      }.contains(e.type);

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final o = response.requestOptions;
    if (OfflineCache.bolehDicache(o) && (response.statusCode ?? 0) == 200) {
      OfflineCache.simpan(o, response.data);
      OfflineCache.offlineSejak.value = null;
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final o = err.requestOptions;
    if (OfflineCache.bolehDicache(o) && _gangguanJaringan(err)) {
      final cache = OfflineCache.ambil(o);
      if (cache != null) {
        final (body, waktu) = cache;
        final lama = OfflineCache.offlineSejak.value;
        OfflineCache.offlineSejak.value = lama == null || waktu.isBefore(lama) ? waktu : lama;
        handler.resolve(Response(
            requestOptions: o, data: body, statusCode: 200, extra: {'offline': true}));
        return;
      }
    }
    handler.next(err);
  }
}

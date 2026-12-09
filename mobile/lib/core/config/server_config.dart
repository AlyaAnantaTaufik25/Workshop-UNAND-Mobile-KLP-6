import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';

/// Alamat server yang bisa diganti dari aplikasi (layar login → ikon pengaturan),
/// sehingga APK tidak perlu di-build ulang saat alamat tunnel/hosting berubah.
/// Kosong = memakai alamat bawaan dari `--dart-define` (API_BASE_URL).
class ServerConfig {
  ServerConfig._();

  static const _box = 'pengaturan';
  static const _kunci = 'api_base_url';

  /// Alamat yang sedang dipakai di luar bawaan (null = bawaan)
  static final ValueNotifier<String?> override = ValueNotifier<String?>(null);

  /// Normalisasi masukan pengguna menjadi base URL API (`https://host/api/v1`).
  /// Mengembalikan null bila bukan URL http(s) yang valid.
  static String? normalisasi(String masukan) {
    var v = masukan.trim();
    if (v.isEmpty) return null;
    if (!v.contains('://')) v = 'https://$v';
    final uri = Uri.tryParse(v);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      return null;
    }
    var path = uri.path.replaceAll(RegExp(r'/+$'), '');
    if (!path.endsWith('/api/v1')) path = '$path/api/v1';
    return uri.replace(path: path, query: null, fragment: null).toString().replaceAll(RegExp(r'[?#]$'), '');
  }

  /// Dipanggil sekali saat aplikasi mulai (setelah Hive siap)
  static Future<void> muat() async {
    try {
      final box = await Hive.openBox<String>(_box);
      final v = box.get(_kunci);
      override.value = (v == null || v.isEmpty) ? null : v;
    } catch (e) {
      debugPrint('[ServerConfig] tidak tersedia: $e');
    }
  }

  /// Simpan alamat baru; null/kosong = kembali ke bawaan
  static Future<void> simpan(String? baseUrl) async {
    final v = (baseUrl == null || baseUrl.isEmpty) ? null : baseUrl;
    override.value = v;
    try {
      final box = await Hive.openBox<String>(_box);
      if (v == null) {
        await box.delete(_kunci);
      } else {
        await box.put(_kunci, v);
      }
    } catch (e) {
      debugPrint('[ServerConfig] gagal menyimpan: $e');
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';

/// Dulu alamat server bisa diganti dari layar login (saat masih memakai link
/// tunnel sementara). Kini aplikasi memakai domain tetap dari build, jadi
/// alamat lama yang mungkin masih tersimpan di perangkat dihapus saat mulai.
class ServerConfig {
  ServerConfig._();

  static const _box = 'pengaturan';
  static const _kunci = 'api_base_url';

  /// Dipanggil sekali saat aplikasi mulai (setelah Hive siap)
  static Future<void> muat() async {
    try {
      final box = await Hive.openBox<String>(_box);
      if (box.containsKey(_kunci)) await box.delete(_kunci);
    } catch (e) {
      debugPrint('[ServerConfig] tidak tersedia: $e');
    }
  }
}

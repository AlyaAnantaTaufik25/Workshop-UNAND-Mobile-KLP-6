import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';

class ServerConfig {
  ServerConfig._();

  static const _box = 'pengaturan';
  static const _kunci = 'api_base_url';

  static Future<void> muat() async {
    try {
      final box = await Hive.openBox<String>(_box);
      if (box.containsKey(_kunci)) await box.delete(_kunci);
    } catch (e) {
      debugPrint('[ServerConfig] tidak tersedia: $e');
    }
  }
}

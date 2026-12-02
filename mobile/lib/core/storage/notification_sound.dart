import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Nyala/mati bunyi & getar notifikasi real-time, disimpan per perangkat.
class NotificationSoundSetting extends StateNotifier<bool> {
  NotificationSoundSetting([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage(),
        super(true) {
    _load();
  }

  static const _key = 'notif_sound';
  final FlutterSecureStorage _storage;

  Future<void> _load() async {
    try {
      final value = await _storage.read(key: _key);
      if (mounted && value != null) state = value != 'off';
    } catch (_) {
      // Penyimpanan tidak tersedia: tetap gunakan bawaan (aktif)
    }
  }

  Future<void> set(bool enabled) async {
    state = enabled;
    try {
      await _storage.write(key: _key, value: enabled ? 'on' : 'off');
    } catch (_) {}
  }
}

final notificationSoundProvider =
    StateNotifierProvider<NotificationSoundSetting, bool>(
        (ref) => NotificationSoundSetting());

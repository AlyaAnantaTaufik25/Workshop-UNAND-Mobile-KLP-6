import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

// ignore_for_file: deprecated_member_use

import '../config/env.dart';
import '../constants/api_endpoints.dart';

class PushService {
  PushService._();

  static bool _siap = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;

  static bool get aktif => _siap;

  static Future<void> init() async {
    if (_siap || kIsWeb || !Env.pushConfigured) return;
    try {
      await Firebase.initializeApp(
          options: const FirebaseOptions(
              apiKey: Env.firebaseApiKey,
              appId: Env.firebaseAppId,
              messagingSenderId: Env.firebaseSenderId,
              projectId: Env.firebaseProjectId));
      _siap = true;
    } catch (e) {
      debugPrint('[Push] Firebase tidak dapat dimulai: $e');
    }
  }

  static Future<void> daftarkan(Dio dio) async {
    if (!_siap) return;
    try {
      final izin = await FirebaseMessaging.instance.requestPermission();
      if (izin.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await _kirimToken(dio, token);
      await _refreshSub?.cancel();
      _refreshSub = FirebaseMessaging.instance.onTokenRefresh
          .listen((t) => _kirimToken(dio, t));
    } catch (e) {
      debugPrint('[Push] Pendaftaran token gagal: $e');
    }
  }

  static Future<void> _kirimToken(Dio dio, String token) async {
    _token = token;
    await dio.post(ApiEndpoints.notificationDevices, data: {
      'token': token,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    });
  }

  static Future<void> lepas(Dio dio) async {
    if (!_siap) return;
    await _refreshSub?.cancel();
    _refreshSub = null;
    final token = _token ?? await FirebaseMessaging.instance.getToken().catchError((_) => null);
    try {
      if (token != null) {
        await dio.delete(ApiEndpoints.notificationDevices, data: {'token': token});
      }
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    _token = null;
  }

  static Future<void> dengarkanKetukan(void Function(String link) buka) async {
    if (!_siap) return;
    FirebaseMessaging.onMessageOpenedApp
        .listen((m) => buka(m.data['link']?.toString() ?? ''));
    final awal = await FirebaseMessaging.instance.getInitialMessage();
    if (awal != null) buka(awal.data['link']?.toString() ?? '');
  }
}

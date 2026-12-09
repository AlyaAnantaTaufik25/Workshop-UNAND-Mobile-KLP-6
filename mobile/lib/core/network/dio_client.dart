import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/env.dart';
import '../storage/session_storage.dart';
import '../storage/offline_cache.dart';
import 'auth_interceptor.dart';

/// Provider klien Dio terpusat
class DioClient {
  final Dio dio;
  final SessionStorage sessionStorage;

  DioClient({
    required this.sessionStorage,
    Dio? customDio,
    void Function()? onSessionExpired,
  }) : dio = customDio ?? Dio() {
    dio.options = BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(milliseconds: Env.connectTimeout),
      receiveTimeout: const Duration(milliseconds: Env.receiveTimeout),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    // Alamat server bisa diganti dari aplikasi tanpa build ulang:
    // setiap request memakai base URL terkini.
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      o.baseUrl = Env.apiBaseUrl;
      h.next(o);
    }));

    // Pasang AuthInterceptor
    dio.interceptors.add(
      AuthInterceptor(
        sessionStorage: sessionStorage,
        onSessionExpired: onSessionExpired,
      ),
    );

    // Sinyal buruk → data terakhir (katalog, Workshop Saya, sertifikat) dari cache perangkat
    dio.interceptors.add(OfflineCacheInterceptor());

    // Logging interceptor HANYA aktif saat mode debug
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: true,
          requestBody: true,
          responseHeader: false,
          responseBody: true,
          error: true,
          logPrint: (obj) => debugPrint('[DIO] $obj'),
        ),
      );
    }
  }
}


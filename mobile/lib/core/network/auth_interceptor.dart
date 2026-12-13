import 'package:dio/dio.dart';
import '../storage/session_storage.dart';

class AuthInterceptor extends Interceptor {
  final SessionStorage _sessionStorage;
  final void Function()? onSessionExpired;

  AuthInterceptor({
    required SessionStorage sessionStorage,
    this.onSessionExpired,
  }) : _sessionStorage = sessionStorage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _sessionStorage.getToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) {
      await _sessionStorage.clearSession();
      onSessionExpired?.call();
    }
    handler.next(err);
  }
}


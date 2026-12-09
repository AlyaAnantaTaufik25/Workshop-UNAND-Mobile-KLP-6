import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';

/// Hasil login/registrasi: token JWT + profil pengguna
class AuthSession {
  const AuthSession({required this.token, required this.profile});
  final String token;
  final ParticipantProfile profile;
}

/// Service API Autentikasi (POST /auth/login, /auth/register, GET/PUT /auth/me)
class AuthApiService {
  final Dio _dio;

  AuthApiService(this._dio);

  AuthSession _session(dynamic data) {
    final map = jsonMap(data);
    return AuthSession(
      token: jsonString(map['token']),
      profile: ParticipantProfile.fromJson(jsonMap(map['user'])),
    );
  }

  /// Login dengan email & kata sandi
  Future<AuthSession> login({
    required String email,
    required String password,
  }) =>
      apiCall(
        () => _dio.post(ApiEndpoints.authLogin,
            data: {'email': email, 'password': password}),
        _session,
      );

  /// Profil pengguna yang sedang login
  Future<ParticipantProfile> getProfile() => apiCall(
        () => _dio.get(ApiEndpoints.authMe),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  /// Mengganti foto profil (PUT /auth/me/photo) — data URL gambar
  Future<ParticipantProfile> updatePhoto(String dataUrl) => apiCall(
        () => _dio.put(ApiEndpoints.authPhoto, data: {'foto': dataUrl}),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  /// Menghapus foto profil (DELETE /auth/me/photo)
  Future<ParticipantProfile> removePhoto() => apiCall(
        () => _dio.delete(ApiEndpoints.authPhoto),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  /// Mengganti kata sandi (PUT /auth/me/password)
  Future<void> changePassword(
          {required String oldPassword, required String newPassword}) =>
      apiCall(
          () => _dio.put(ApiEndpoints.authPassword,
              data: {'oldPassword': oldPassword, 'newPassword': newPassword}),
          (_) {});

  /// Lupa kata sandi: kirim permintaan reset ke Humas (POST /auth/password-reset-request).
  /// Server selalu membalas pesan yang sama agar keberadaan akun tidak bocor.
  Future<String> requestPasswordReset(String nim) => apiCall(
        () => _dio.post(ApiEndpoints.authPasswordResetRequest,
            data: {'email': nim.trim()}),
        (data) => jsonString(jsonMap(data)['pesan']),
      );

  /// Logout sesi (dicatat di audit log server)
  Future<void> logout() =>
      apiCall(() => _dio.post(ApiEndpoints.authLogout), (_) {});
}

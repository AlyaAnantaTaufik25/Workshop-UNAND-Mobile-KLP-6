import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';

class AuthSession {
  const AuthSession({required this.token, required this.profile});
  final String token;
  final ParticipantProfile profile;
}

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

  Future<AuthSession> login({
    required String email,
    required String password,
  }) =>
      apiCall(
        () => _dio.post(ApiEndpoints.authLogin,
            data: {'email': email, 'password': password}),
        _session,
      );

  Future<ParticipantProfile> getProfile() => apiCall(
        () => _dio.get(ApiEndpoints.authMe),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  Future<ParticipantProfile> updatePhoto(String dataUrl) => apiCall(
        () => _dio.put(ApiEndpoints.authPhoto, data: {'foto': dataUrl}),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  Future<ParticipantProfile> removePhoto() => apiCall(
        () => _dio.delete(ApiEndpoints.authPhoto),
        (data) => ParticipantProfile.fromJson(jsonMap(data)),
      );

  Future<void> changePassword(
          {required String oldPassword, required String newPassword}) =>
      apiCall(
          () => _dio.put(ApiEndpoints.authPassword,
              data: {'oldPassword': oldPassword, 'newPassword': newPassword}),
          (_) {});

  Future<String> requestPasswordReset(String nim) => apiCall(
        () => _dio.post(ApiEndpoints.authPasswordResetRequest,
            data: {'email': nim.trim()}),
        (data) => jsonString(jsonMap(data)['pesan']),
      );

  Future<void> logout() =>
      apiCall(() => _dio.post(ApiEndpoints.authLogout), (_) {});
}

import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_call.dart';
import '../../workshops/data/workshop_api_service.dart';

/// Service API Pendaftaran Workshop Peserta
class RegistrationApiService {
  final Dio _dio;

  RegistrationApiService(this._dio);

  /// POST /registrations — mendaftar (ditolak 422 bila kuota penuh). Mengembalikan detail kegiatan terbaru beserta pendaftaran saya.
  /// [answers] = jawaban form pendaftaran kustom `{questionId: nilai}`
  /// (berkas: `{dataUrl, nama}`).
  Future<WorkshopWithRegistration> registerToWorkshop(String workshopId,
          {Map<String, dynamic>? answers}) =>
      apiCall(
        () => _dio.post(ApiEndpoints.registrations,
            data: {
              'workshopId': workshopId,
              if (answers != null && answers.isNotEmpty) 'jawaban': answers,
            },
            options: Options(receiveTimeout: const Duration(minutes: 2))),
        WorkshopWithRegistration.fromJson,
      );

  /// PUT /registrations/:id/jawaban — melengkapi/mengubah jawaban form
  Future<WorkshopWithRegistration> updateAnswers(
          int registrationId, Map<String, dynamic> answers) =>
      apiCall(
        () => _dio.put(ApiEndpoints.registrationAnswers(registrationId),
            data: {'jawaban': answers},
            options: Options(receiveTimeout: const Duration(minutes: 2))),
        WorkshopWithRegistration.fromJson,
      );

  /// PATCH /registrations/:id/cancel — membatalkan pendaftaran
  Future<WorkshopWithRegistration> cancelRegistration(int registrationId) =>
      apiCall(
        () => _dio.patch(ApiEndpoints.cancelRegistration(registrationId)),
        WorkshopWithRegistration.fromJson,
      );
}

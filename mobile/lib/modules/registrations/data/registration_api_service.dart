import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_call.dart';
import '../../workshops/data/workshop_api_service.dart';

class RegistrationApiService {
  final Dio _dio;

  RegistrationApiService(this._dio);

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

  Future<WorkshopWithRegistration> updateAnswers(
          int registrationId, Map<String, dynamic> answers) =>
      apiCall(
        () => _dio.put(ApiEndpoints.registrationAnswers(registrationId),
            data: {'jawaban': answers},
            options: Options(receiveTimeout: const Duration(minutes: 2))),
        WorkshopWithRegistration.fromJson,
      );

  Future<WorkshopWithRegistration> cancelRegistration(int registrationId) =>
      apiCall(
        () => _dio.patch(ApiEndpoints.cancelRegistration(registrationId)),
        WorkshopWithRegistration.fromJson,
      );
}

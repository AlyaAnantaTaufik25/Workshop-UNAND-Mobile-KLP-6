import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';

class WorkshopWithRegistration {
  const WorkshopWithRegistration(this.workshop, this.registration);
  final Workshop workshop;
  final Registration? registration;

  factory WorkshopWithRegistration.fromJson(dynamic data) {
    final json = jsonMap(data);
    final workshop = Workshop.fromJson(json);
    final mine = json['myRegistration'];
    return WorkshopWithRegistration(
        workshop, mine is Map ? Registration.fromJson(jsonMap(mine), workshop) : null);
  }
}

class WorkshopRecommendation {
  const WorkshopRecommendation(this.workshopId, this.reason);
  final String workshopId;
  final String reason;

  factory WorkshopRecommendation.fromJson(Map<String, dynamic> json) =>
      WorkshopRecommendation(
          jsonString(json['slug']).isNotEmpty
              ? jsonString(json['slug'])
              : jsonString(json['id']),
          jsonString(json['alasanRekomendasi'], 'Pendaftaran masih dibuka'));
}

class WorkshopApiService {
  final Dio _dio;

  WorkshopApiService(this._dio);

  Future<List<WorkshopWithRegistration>> getWorkshops({String? search}) =>
      apiCall(
        () => _dio.get(ApiEndpoints.workshops,
            queryParameters: {
              if (search != null && search.isNotEmpty) 'search': search
            }),
        (data) =>
            jsonList(data).map(WorkshopWithRegistration.fromJson).toList(),
      );

  Future<List<WorkshopRecommendation>> getRecommendations({int limit = 5}) =>
      apiCall(
        () => _dio.get(ApiEndpoints.workshopRecommendations,
            queryParameters: {'limit': limit}),
        (data) => jsonList(jsonMap(data)['items'])
            .map((e) => WorkshopRecommendation.fromJson(jsonMap(e)))
            .toList(),
      );

  Future<WorkshopWithRegistration> getWorkshopDetail(String idOrSlug) =>
      apiCall(() => _dio.get(ApiEndpoints.workshopDetail(idOrSlug)),
          WorkshopWithRegistration.fromJson);
}

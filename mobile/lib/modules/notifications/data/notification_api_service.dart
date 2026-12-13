import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';

class NotificationApiService {
  final Dio _dio;

  NotificationApiService(this._dio);

  Future<List<AppNotification>> getNotifications() => apiCall(
        () => _dio.get(ApiEndpoints.notifications),
        (data) => jsonList(data)
            .map((e) => AppNotification.fromJson(jsonMap(e)))
            .toList(),
      );

  Future<void> markRead({int? id}) => apiCall(
        () => _dio.patch(ApiEndpoints.notificationsRead,
            data: {if (id != null) 'id': id}),
        (_) {},
      );
}

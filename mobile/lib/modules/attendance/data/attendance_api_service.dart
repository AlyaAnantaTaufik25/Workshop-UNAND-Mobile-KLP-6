import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';
import '../../workshops/data/workshop_api_service.dart';

class AttendanceApiService {
  final Dio _dio;

  AttendanceApiService(this._dio);

  Future<WorkshopWithRegistration> checkIn({
    required String workshopId,
    String? code,
    double? latitude,
    double? longitude,
    double? accuracy,
    bool mocked = false,
    DateTime? positionTime,
  }) =>
      apiCall(
        () => _dio.post(ApiEndpoints.attendanceCheckIn, data: {
          'workshopId': workshopId,
          if (code != null && code.isNotEmpty) 'code': code,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (latitude != null) ...{
            'mock': mocked,
            if (accuracy != null) 'accuracy': accuracy,
            if (positionTime != null) 'posisiAt': positionTime.millisecondsSinceEpoch,
            'dikirimAt': DateTime.now().millisecondsSinceEpoch,
            'sumber': switch (defaultTargetPlatform) {
              TargetPlatform.iOS => 'ios',
              TargetPlatform.android => 'android',
              _ => 'web',
            },
          },
        }),
        WorkshopWithRegistration.fromJson,
      );

  Future<WorkshopWithRegistration> uploadEvidence({
    required String workshopId,
    required ScreenshotEvidence evidence,
    String? tanggal,
  }) =>
      apiCall(
        () => _dio.post(ApiEndpoints.attendanceUpload, data: {
          'workshopId': workshopId,
          if (tanggal != null) 'tanggal': tanggal,
          'fileName': evidence.name,
          'fileData':
              'data:${evidence.mimeType};base64,${base64Encode(evidence.bytes)}',
        }),
        WorkshopWithRegistration.fromJson,
      );
}

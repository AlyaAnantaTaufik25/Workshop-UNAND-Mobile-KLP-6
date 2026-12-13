import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';
import '../../workshops/data/workshop_api_service.dart';

/// Service API Presensi Kehadiran
class AttendanceApiService {
  final Dio _dio;

  AttendanceApiService(this._dio);

  /// Presensi offline: kode dari QR panitia + lokasi GPS (POST /attendance/check-in)
  ///
  /// Kegagalan dilempar sebagai `ApiException` dengan `state`:
  /// `invalid-code`, `outside-radius`, `location-denied`, `not-open`,
  /// `closed`, `not-registered`, `waiting-list`, `present`, `pending`,
  /// `fake-gps` (lokasi palsu terdeteksi), `stale-location` (titik lokasi usang).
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
          // Anti fake GPS: diperiksa & dicatat server (percobaan lokasi palsu terlihat oleh panitia)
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

  /// Presensi online: unggah screenshot bukti (POST /attendance/upload).
  /// Satu form per sesi ([tanggal] ISO); langsung tercatat hadir tanpa verifikasi.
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

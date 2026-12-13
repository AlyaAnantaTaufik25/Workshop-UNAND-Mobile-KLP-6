import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_models.dart';
import '../../../core/network/api_call.dart';
import '../../../core/network/api_exceptions.dart';

class CertificateApiService {
  final Dio _dio;

  CertificateApiService(this._dio);

  Future<List<Certificate>> getMyCertificates() => apiCall(
        () => _dio.get(ApiEndpoints.myCertificates),
        (data) => jsonList(data)
            .map((e) => Certificate.fromJson(jsonMap(e)))
            .toList(),
      );

  Future<CertificateVerification> verifyCertificate(String serialNumber) =>
      apiCall(
        () => _dio.get(ApiEndpoints.verifyCertificate(serialNumber.trim())),
        (data) => CertificateVerification.fromJson(jsonMap(data)),
      );

  Future<Uint8List> downloadCertificatePdf(String code,
      {bool prefetch = false}) async {
    try {
      final response = await _dio.get<List<int>>(
        ApiEndpoints.downloadCertificate(code),
        queryParameters: prefetch ? const {'prefetch': '1'} : null,
        options: Options(
            responseType: ResponseType.bytes,
            headers: {'Accept': 'application/pdf'}),
      );
      final bytes = response.data ?? const <int>[];
      if (bytes.length < 4 || String.fromCharCodes(bytes.take(4)) != '%PDF') {
        throw const ApiException(message: 'Berkas sertifikat tidak valid.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (e) {
      final raw = e.response?.data;
      if (raw is List<int>) {
        try {
          final decoded = jsonDecode(utf8.decode(raw));
          throw toApiException(DioException(
              requestOptions: e.requestOptions,
              response: Response(
                  requestOptions: e.requestOptions,
                  statusCode: e.response?.statusCode,
                  data: decoded),
              type: e.type));
        } on FormatException catch (_) {}
      }
      throw toApiException(e);
    }
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

class UploadApiService {
  final ApiClient _client = ApiClient();

  /// Uploads a sensitive KYC proof (ID proof, driving license) to the Go backend,
  /// which validates image bytes and encrypts them at rest with AES-256-GCM.
  Future<String?> uploadKycDocument({
    required Uint8List bytes,
    required String fileName,
    String purpose = 'kyc',
  }) async {
    try {
      final formData = FormData.fromMap({
        'purpose': purpose,
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      });

      final response = await _client.post(
        ApiConstants.uploadsKyc,
        data: formData,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data is Map) {
        final body = response.data as Map;
        final data = body['data'] is Map ? body['data'] as Map : body;
        final url = data['url']?.toString();
        if (url != null && url.isNotEmpty) return url;
      }

      if (response.data is Map) {
        final msg = response.data['error']?.toString() ??
            response.data['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception(msg);
        }
      }
      throw Exception('KYC upload failed (HTTP ${response.statusCode})');
    } catch (e) {
      if (kDebugMode) {
        debugPrint("KYC upload failed: $e");
      }
      rethrow;
    }
  }

  /// Uploads a public product catalog image to the Go backend.
  Future<String?> uploadProductImage({
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      });

      final response = await _client.post(
        ApiConstants.uploadsProducts,
        data: formData,
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data is Map) {
        final body = response.data as Map;
        final data = body['data'] is Map ? body['data'] as Map : body;
        final url = data['url']?.toString();
        if (url != null && url.isNotEmpty) return url;
      }
      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Product image upload failed: $e");
      }
      return null;
    }
  }

  /// Downloads decrypted KYC image bytes using authenticated ApiClient credentials.
  Future<Uint8List?> fetchProtectedBytes(String url) async {
    try {
      String path = url.trim();
      final base = ApiConstants.baseUrl;
      if (path.startsWith(base)) {
        path = path.substring(base.length);
      }
      if (!path.startsWith('/') && !path.startsWith('http')) {
        path = '/$path';
      }

      final response = await _client.dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      if (response.statusCode == 200 && response.data != null) {
        return Uint8List.fromList(response.data!);
      }
      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Protected image fetch failed: $e");
      }
      return null;
    }
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class ImgBBService {
  static const String _envApiKey = String.fromEnvironment('IMGBB_API_KEY');
  final String apiKey;
  final Dio _dio = Dio();

  ImgBBService({String? apiKey}) : apiKey = apiKey ?? _envApiKey;

  bool get isConfigured => apiKey.trim().isNotEmpty;

  Future<Map<String, String>?> uploadBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (!isConfigured) {
      if (kDebugMode) {
        debugPrint("ImgBBService skipped: IMGBB_API_KEY not configured");
      }
      return null;
    }
    try {
      final formData = FormData.fromMap({
        "key": apiKey,
        "image": MultipartFile.fromBytes(
          bytes,
          filename: fileName,
        ),
        "name": fileName,
      });

      final response = await _dio
          .post(
            "https://api.imgbb.com/1/upload",
            data: formData,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 && response.data != null) {
        return {
          "url": response.data['data']['url'] ?? '',
          "delete_url": response.data['data']['delete_url'] ?? '',
        };
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint("ImgBB uploadBytes Error: $e");
      }
    }
    return null;
  }

  Future<Map<String, String>?> uploadImage(
    XFile imageFile,
    String sellerId,
    String productName,
  ) async {
    if (!isConfigured) {
      if (kDebugMode) {
        debugPrint("ImgBBService skipped: IMGBB_API_KEY not configured");
      }
      return null;
    }
    try {
      final safeProductName =
          productName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_').toLowerCase();
      final fileName =
          "${sellerId}_${safeProductName}_${DateTime.now().millisecondsSinceEpoch}.jpg";

      return await uploadBytes(
        bytes: await imageFile.readAsBytes(),
        fileName: fileName,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint("ImgBB Upload Error: $e");
      }
    }
    return null;
  }

  Future<void> deleteImage(String deleteUrl) async {
    if (kDebugMode) {
      debugPrint("ImgBB manual deletion link: $deleteUrl");
    }
  }
}

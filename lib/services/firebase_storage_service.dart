import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Uploads a file buffer to Firebase Storage and returns the download URL.
  Future<String?> uploadDocument({
    required Uint8List fileBytes,
    required String uid,
    required String folderName,
    required String fileName,
  }) async {
    try {
      // Create a reference to 'folderName/uid/fileName'
      final ref = _storage.ref().child(folderName).child(uid).child(fileName);

      // Putting data since we're supporting web uploads
      UploadTask uploadTask = ref.putData(fileBytes);
      
      TaskSnapshot snapshot = await uploadTask;
      String downloadUrl = await snapshot.ref.getDownloadURL();
      
      return downloadUrl;
    } catch (e) {
      debugPrint("Firebase Storage Upload Error: $e");
      return null;
    }
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static const String _webGoogleClientId =
      '125140275293-aunn9gs3qov5mhb5b3uonks9vamg8u4h.apps.googleusercontent.com';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  GoogleSignIn? _googleSignInInstance;

  GoogleSignIn get _googleSignIn => _googleSignInInstance ??= GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: kIsWeb ? null : _webGoogleClientId,
      );

  // 1. Mobile + Password (Sign In)
  // Note: Firebase usually uses Email/Password. For Mobile/Password,
  // you often map "mobile@yourapp.com" or use a custom backend.
  Future<UserCredential?> signInWithPhoneAndPassword(String identifier, String password) async {
    try {
      String identifierClean = identifier.trim();
      String email = identifierClean;
      
      // If it looks like a mobile number (10 digits or starts with +91)
      if (!identifierClean.contains('@') && 
          (RegExp(r'^\d{10}$').hasMatch(identifierClean) || identifierClean.startsWith('+91'))) {
        final emailResult = await findEmailByPhone(identifierClean);
        if (emailResult == null) {
          debugPrint("No account found for this mobile number: $identifierClean");
          return null;
        }
        email = emailResult;
      }
      
      return await _auth.signInWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      debugPrint("Error: $e");
      return null;
    }
  }

  Future<String?> findEmailByPhone(String phone) async {
    try {
      debugPrint("--- Firestore Diagnostic ---");
      // Check for emulator usage
      try {
        final settings = FirebaseFirestore.instance.settings;
        debugPrint("Firestore Persistence: ${settings.persistenceEnabled}");
        // We can't directly check 'host' easily without more complex reflection or looking at initialization code,
        // but we can try to see if it's connected differently.
      } catch (e) {
        debugPrint("Could not read Firestore settings: $e");
      }

      String cleanPhone = phone.trim();
      if (cleanPhone.startsWith('+91')) {
        cleanPhone = cleanPhone.substring(3);
      }
      
      debugPrint("Starting Firestore lookup for phone: '$cleanPhone'");
      
      // Verification: Check if any users exist in the collection at all
      final countSnapshot = await FirebaseFirestore.instance.collection('users').limit(1).get();
      debugPrint("Collection 'users' check: ${countSnapshot.docs.length} docs found in initial limit(1) check.");

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('phone', isEqualTo: cleanPhone)
          .get();
      
      debugPrint("Query returned ${snapshot.docs.length} documents for phone '$cleanPhone'");
      
      if (snapshot.docs.isNotEmpty) {
        final email = snapshot.docs.first.data()['email'] as String?;
        debugPrint("Success: Found email $email");
        return email;
      }

      // Try with +91 version just in case it was saved with it
      final snapshot91 = await FirebaseFirestore.instance
          .collection('users')
          .where('phone', isEqualTo: "+91$cleanPhone")
          .get();
      
      if (snapshot91.docs.isNotEmpty) {
        final email = snapshot91.docs.first.data()['email'] as String?;
        debugPrint("Success (with +91): Found email $email");
        return email;
      }

      debugPrint("Failure: No account found for phone '$cleanPhone' or '+91$cleanPhone'");
      return null;
    } catch (e) {
      debugPrint("Firestore lookup error: $e");
      return null;
    }
  }

  // 2. Mobile + OTP
  Future<void> verifyPhone(
    String phone,
    Function(String verificationId) codeSent, {
    Function(String errorMessage)? onError,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: "+91$phone", // India country code
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Auto-retrieval on Android — sign in silently
        await _auth.signInWithCredential(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        final msg = e.message ?? "Phone verification failed.";
        debugPrint("Verification Failed: $msg");
        onError?.call(msg);
      },
      codeSent: (String verificationId, int? resendToken) {
        codeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<UserCredential?> signInWithOTP(String verificationId, String smsCode) async {
    AuthCredential credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return await _auth.signInWithCredential(credential);
  }

  // 3. Google Login tokens for Go Backend verification (single window per platform)
  Future<Map<String, String?>?> getGoogleOAuthTokens() async {
    if (kIsWeb) {
      try {
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile')
          ..setCustomParameters({'prompt': 'select_account'});
        final userCred = await _auth.signInWithPopup(provider);
        final cred = userCred.credential;
        final firebaseIdToken = await userCred.user?.getIdToken();
        final idToken = cred is OAuthCredential ? cred.idToken : null;
        final accessToken = cred is OAuthCredential ? cred.accessToken : null;

        if ((firebaseIdToken == null || firebaseIdToken.isEmpty) &&
            (idToken == null || idToken.isEmpty) &&
            (accessToken == null || accessToken.isEmpty)) {
          throw Exception('Google did not return an authentication token.');
        }

        return {
          'firebase_id_token': firebaseIdToken,
          'id_token': idToken,
          'access_token': accessToken,
          'email': userCred.user?.email,
        };
      } on FirebaseAuthException catch (fe) {
        if (fe.code == 'popup-closed-by-user' ||
            fe.code == 'cancelled-popup-request') {
          return null;
        }
        throw Exception(fe.message ?? 'Google Sign-In failed.');
      }
    }

    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null; // User cancelled

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    if ((googleAuth.idToken == null || googleAuth.idToken!.isEmpty) &&
        (googleAuth.accessToken == null || googleAuth.accessToken!.isEmpty)) {
      throw Exception('Google did not return an authentication token.');
    }

    return {
      'id_token': googleAuth.idToken,
      'access_token': googleAuth.accessToken,
      'email': googleUser.email,
    };
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      // 1. Trigger the Google Authentication flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // User cancelled the picker

      // 2. Obtain auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 3. Create a new credential for Firebase
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 4. Sign in to Firebase with the Google credential
      // This will automatically create an account if it doesn't exist.
      return await _auth.signInWithCredential(credential);

    } catch (e) {
      debugPrint("Google Sign-In Error: $e");
      return null;
    }
  }

  Future<void> sendPasswordReset(String identifier) async {
    try {
      String identifierClean = identifier.trim();
      String email = identifierClean;
      
      // If it looks like a mobile number (10 digits or starts with +91)
      if (!identifierClean.contains('@') && 
          (RegExp(r'^\d{10}$').hasMatch(identifierClean) || identifierClean.startsWith('+91'))) {
        final emailResult = await findEmailByPhone(identifierClean);
        if (emailResult == null) {
          throw Exception("No account found for this mobile number: $identifierClean");
        }
        email = emailResult;
      }
      
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  // Sign out
  Future<void> signOut() async {
    if (!kIsWeb) {
      await _googleSignIn.signOut();
    }
    await _auth.signOut();
  }



  Future<void> syncUserToFirestore(User user) async {
    final userDoc = FirebaseFirestore.instance.collection('users').doc(user.uid);

    // Use 'set' with 'merge: true' so we don't overwrite
    // existing data (like their Role) if they login again.
    await userDoc.set({
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoURL': user.photoURL,
      'lastLogin': FieldValue.serverTimestamp(),
      // We leave 'role' out here so we don't overwrite it
      // if they already picked 'Farmer' or 'Buyer'
    }, SetOptions(merge: true));
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/firebase/firebase_emulator.dart';

part 'auth_repository.g.dart';

@riverpod
AuthRepository authRepository(Ref ref) => AuthRepository();

class AuthRepository {
  final _auth = FirebaseAuth.instance;
  final _googleSignIn = GoogleSignIn();

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  // Auth エミュレーターは署名なしの JSON を ID トークンとして受け付ける
  static const _emulatorIdToken =
      '{"sub": "dev-user", "email": "${FirebaseEmulator.devUserEmail}", "email_verified": true}';

  Future<UserCredential> signInWithGoogle() async {
    if (FirebaseEmulator.isEnabled) {
      return _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: _emulatorIdToken),
      );
    }

    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) throw Exception('サインインがキャンセルされました');
    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await Future.wait([_auth.signOut(), _googleSignIn.signOut()]);
  }
}

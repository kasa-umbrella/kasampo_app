import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../utils/app_logger.dart';

/// Firebase エミュレーターへの接続設定。
///
/// `--dart-define=USE_FIREBASE_EMULATOR=true` を付けて起動したときだけ有効になる。
/// リリースビルドでは指定しても無効。
class FirebaseEmulator {
  FirebaseEmulator._();

  static const bool isEnabled =
      !kReleaseMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR');

  // Android エミュレーターでは各パッケージが localhost を 10.0.2.2 に置き換える
  static const String _host = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: 'localhost',
  );

  // firebase.json の emulators と合わせること
  static const int _authPort = 9099;
  static const int _firestorePort = 8080;
  static const int _storagePort = 9199;

  /// エミュレーターにだけ存在する開発用ユーザー。
  static const String devUserEmail = 'dev@example.com';

  /// Firebase の初期化直後、各サービスを使う前に呼ぶ。
  static Future<void> connect() async {
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    await FirebaseStorage.instance.useStorageEmulator(_host, _storagePort);
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    appLogger.i('[Firebase] エミュレーターに接続: $_host');
  }

  /// 接続先を切り替える前のログインが端末に残っていたら外す。
  ///
  /// 残ったままだとユーザー情報を取得できず、スプラッシュ画面から進めなくなる。
  static Future<void> discardOtherSession() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final isDevUser = user.email == devUserEmail;
    if (isDevUser != isEnabled) await FirebaseAuth.instance.signOut();
  }
}

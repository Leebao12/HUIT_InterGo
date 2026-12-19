import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:google_sign_in/google_sign_in.dart' as google;

import '../../core/network/api_client.dart';
import 'auth_models.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;
}

abstract interface class AuthGateway {
  Stream<firebase.User?> get authStateChanges;

  firebase.User? get currentUser;

  Future<AccountSession> register({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? phone,
  });

  Future<void> signIn({required String email, required String password});

  Future<bool> signInWithGoogle();

  Future<AccountSession> loadCurrentAccount(firebase.User user);

  Future<void> signOut();

  Future<void> requestPasswordReset(String email);

  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  });
}

abstract interface class GoogleIdentityGateway {
  Future<String?> signInAndGetIdToken();

  Future<void> signOut();
}

class FirebaseGoogleIdentityGateway implements GoogleIdentityGateway {
  FirebaseGoogleIdentityGateway(this._googleSignIn, {String? serverClientId})
    : _serverClientId = serverClientId?.trim();

  final google.GoogleSignIn _googleSignIn;
  final String? _serverClientId;
  Future<void>? _initialization;

  Future<void> _initialize() async {
    final serverClientId = _serverClientId;
    final initialization = _initialization ??= _googleSignIn.initialize(
      serverClientId: serverClientId == null || serverClientId.isEmpty
          ? null
          : serverClientId,
    );
    try {
      await initialization;
    } catch (_) {
      if (identical(_initialization, initialization)) _initialization = null;
      rethrow;
    }
  }

  @override
  Future<String?> signInAndGetIdToken() async {
    try {
      await _initialize();
      if (!_googleSignIn.supportsAuthenticate()) {
        throw const AuthFailure(
          'Đăng nhập Google chưa được hỗ trợ trên nền tảng này.',
        );
      }
      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure(
          'Không nhận được mã xác thực Google. Kiểm tra cấu hình OAuth của ứng dụng.',
        );
      }
      return idToken;
    } on google.GoogleSignInException catch (error) {
      if (error.code == google.GoogleSignInExceptionCode.canceled) return null;
      if (error.code ==
          google.GoogleSignInExceptionCode.clientConfigurationError) {
        throw const AuthFailure(
          'Cấu hình đăng nhập Google chưa hợp lệ. Kiểm tra OAuth client và dấu vân tay SHA trong Firebase.',
        );
      }
      throw const AuthFailure('Không thể đăng nhập Google. Vui lòng thử lại.');
    }
  }

  @override
  Future<void> signOut() async {
    if (_initialization == null) return;
    await _googleSignIn.signOut();
  }
}

class FirebaseAuthRepository implements AuthGateway {
  FirebaseAuthRepository(this._auth, this._apiClient, this._googleIdentity);

  final firebase.FirebaseAuth _auth;
  final ApiClient _apiClient;
  final GoogleIdentityGateway _googleIdentity;

  @override
  Stream<firebase.User?> get authStateChanges => _auth.authStateChanges();

  @override
  firebase.User? get currentUser => _auth.currentUser;

  @override
  Future<AccountSession> register({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? phone,
  }) async {
    try {
      final current = _auth.currentUser;
      final user =
          current ??
          (await _auth.createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )).user;
      if (user == null) {
        throw const AuthFailure('Không thể tạo tài khoản Firebase.');
      }
      if (user.email?.trim().toLowerCase() != email.trim().toLowerCase()) {
        throw const AuthFailure(
          'Hãy đăng xuất để đăng ký bằng địa chỉ email khác.',
        );
      }
      await user.updateDisplayName(fullName.trim());
      final token = await _idToken(user);
      try {
        return await _apiClient.register(
          idToken: token,
          role: role,
          fullName: fullName,
          phone: phone,
        );
      } on ApiFailure catch (failure) {
        if (failure.code == 'RESOURCE_CONFLICT') {
          return await _apiClient.currentAccount(token);
        }
        rethrow;
      }
    } on firebase.FirebaseAuthException catch (error) {
      throw AuthFailure(_firebaseMessage(error.code));
    } on ApiFailure catch (error) {
      throw AuthFailure(error.message);
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Không thể xác thực tài khoản.');
      }
    } on firebase.FirebaseAuthException catch (error) {
      throw AuthFailure(_firebaseMessage(error.code));
    } on ApiFailure catch (error) {
      throw AuthFailure(error.message);
    }
  }

  @override
  Future<bool> signInWithGoogle() async {
    try {
      final idToken = await _googleIdentity.signInAndGetIdToken();
      if (idToken == null) return false;
      await _auth.signInWithCredential(
        firebase.GoogleAuthProvider.credential(idToken: idToken),
      );
      return true;
    } on firebase.FirebaseAuthException catch (error) {
      throw AuthFailure(_firebaseMessage(error.code));
    }
  }

  @override
  Future<AccountSession> loadCurrentAccount(firebase.User user) async {
    return _apiClient.currentAccount(await _idToken(user));
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _googleIdentity.signOut();
    } on Object {
      // Firebase has already ended the app session; provider cleanup is best effort.
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await _apiClient.requestPasswordReset(email);
    } on ApiFailure catch (error) {
      throw AuthFailure(error.message);
    }
  }

  @override
  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _apiClient.completePasswordReset(
        email: email,
        code: code,
        newPassword: newPassword,
      );
    } on ApiFailure catch (error) {
      throw AuthFailure(error.message);
    }
  }

  Future<String> _idToken(firebase.User user) async {
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Không nhận được phiên đăng nhập hợp lệ.');
    }
    return token;
  }

  String _firebaseMessage(String code) => switch (code) {
    'invalid-credential' ||
    'user-not-found' ||
    'wrong-password' => 'Email hoặc mật khẩu không chính xác.',
    'email-already-in-use' => 'Email này đã được đăng ký.',
    'account-exists-with-different-credential' => 'Email này đã đăng ký bằng phương thức khác. Hãy đăng nhập bằng phương thức cũ.',
    'operation-not-allowed' =>
      'Phương thức đăng nhập này chưa được bật trong Firebase.',
    'invalid-email' => 'Địa chỉ email không hợp lệ.',
    'weak-password' => 'Mật khẩu phải có ít nhất 8 ký tự.',
    'too-many-requests' =>
      'Bạn đã thử quá nhiều lần. Vui lòng chờ rồi thử lại.',
    'network-request-failed' => 'Không thể kết nối. Kiểm tra mạng rồi thử lại.',
    'user-disabled' => 'Tài khoản Firebase đã bị vô hiệu hóa.',
    _ => 'Không thể xác thực tài khoản. Vui lòng thử lại.',
  };
}

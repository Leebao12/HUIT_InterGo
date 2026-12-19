import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/auth/auth_repository.dart';

class _FakeFirebaseAuth extends Fake implements firebase.FirebaseAuth {
  firebase.AuthCredential? credential;
  bool signedOut = false;

  @override
  Future<firebase.UserCredential> signInWithCredential(
    firebase.AuthCredential credential,
  ) async {
    this.credential = credential;
    return _FakeUserCredential();
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

class _FakeUserCredential extends Fake implements firebase.UserCredential {}

class _FakeGoogleIdentityGateway implements GoogleIdentityGateway {
  _FakeGoogleIdentityGateway(this.idToken);

  final String? idToken;
  bool signedOut = false;

  @override
  Future<String?> signInAndGetIdToken() async => idToken;

  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

void main() {
  late _FakeFirebaseAuth firebaseAuth;
  late _FakeGoogleIdentityGateway googleIdentity;
  late FirebaseAuthRepository repository;

  setUp(() {
    firebaseAuth = _FakeFirebaseAuth();
    googleIdentity = _FakeGoogleIdentityGateway('google-id-token');
    repository = FirebaseAuthRepository(
      firebaseAuth,
      ApiClient(baseUrl: 'https://api.example.test/api'),
      googleIdentity,
    );
  });

  test('exchanges the Google ID token for a Firebase session', () async {
    expect(await repository.signInWithGoogle(), isTrue);
    expect(firebaseAuth.credential?.providerId, 'google.com');
  });

  test('treats a canceled Google picker as no sign-in', () async {
    googleIdentity = _FakeGoogleIdentityGateway(null);
    repository = FirebaseAuthRepository(
      firebaseAuth,
      ApiClient(baseUrl: 'https://api.example.test/api'),
      googleIdentity,
    );

    expect(await repository.signInWithGoogle(), isFalse);
    expect(firebaseAuth.credential, isNull);
  });

  test(
    'clears the Firebase session and Google provider selection on sign-out',
    () async {
      await repository.signOut();

      expect(firebaseAuth.signedOut, isTrue);
      expect(googleIdentity.signedOut, isTrue);
    },
  );
}

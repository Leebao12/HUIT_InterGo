import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart' as google;

import '../../core/config/build_environment.dart';
import '../../core/network/api_client.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

final accountRevokedNotice = ValueNotifier<String?>(null);

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: BuildEnvironment.apiBaseUrl,
    onAccountRevoked: (code) {
      accountRevokedNotice.value = code == 'ACCOUNT_DISABLED'
          ? 'Tài khoản này đã bị vô hiệu hóa.'
          : 'Tài khoản đang bị khóa. Vui lòng liên hệ quản trị viên.';
      Future.microtask(() async {
        try {
          await firebase.FirebaseAuth.instance.signOut();
          await google.GoogleSignIn.instance.signOut();
        } catch (_) {
          // Ignore sign-out errors if Firebase/Google is not initialized.
        }
      });
    },
  ),
);

final googleIdentityGatewayProvider = Provider<GoogleIdentityGateway>(
  (ref) => FirebaseGoogleIdentityGateway(
    google.GoogleSignIn.instance,
    serverClientId: BuildEnvironment.googleServerClientId,
  ),
);

final authGatewayProvider = Provider<AuthGateway?>((ref) {
  if (!ref.watch(firebaseClientConfiguredProvider)) return null;
  return FirebaseAuthRepository(
    firebase.FirebaseAuth.instance,
    ref.watch(apiClientProvider),
    ref.watch(googleIdentityGatewayProvider),
  );
});

final firebaseUserProvider = StreamProvider<firebase.User?>((ref) {
  final auth = ref.watch(authGatewayProvider);
  return auth?.authStateChanges ?? Stream<firebase.User?>.value(null);
});

final isGoogleSignInProvider = Provider<bool>((ref) {
  final user = ref.watch(firebaseUserProvider).asData?.value;
  if (user == null) return false;
  return user.providerData.any((info) => info.providerId == 'google.com');
});

final hasPasswordProvider = Provider<bool>((ref) {
  final user = ref.watch(firebaseUserProvider).asData?.value;
  if (user == null) return false;
  return user.providerData.any((info) => info.providerId == 'password');
});

final firebaseIdTokenProvider = FutureProvider<String?>((ref) async {
  final user = await ref.watch(firebaseUserProvider.future);
  return user?.getIdToken();
});

final authSessionProvider = FutureProvider<AccountSession?>((ref) async {
  final user = await ref.watch(firebaseUserProvider.future);
  if (user == null) return null;
  final auth = ref.watch(authGatewayProvider);
  if (auth == null) return null;

  try {
    final account = await auth.loadCurrentAccount(user);
    if (account.status != AccountStatus.active) {
      accountRevokedNotice.value = account.status == AccountStatus.disabled
          ? 'Tài khoản này đã bị vô hiệu hóa.'
          : 'Tài khoản đang bị khóa. Vui lòng liên hệ quản trị viên.';
      await auth.signOut();
      return null;
    }
    return account;
  } on ApiFailure catch (failure) {
    if (failure.code == 'ACCOUNT_LOCKED' ||
        failure.code == 'ACCOUNT_DISABLED') {
      accountRevokedNotice.value = failure.message;
      await auth.signOut();
      return null;
    }
    if (failure.statusCode == 401 &&
        failure.code == 'AUTHENTICATION_REQUIRED') {
      return null;
    }
    rethrow;
  }
});

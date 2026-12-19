import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/auth/auth_repository.dart';
import 'package:interngo_mobile/features/auth/auth_screens.dart';

class _FakeAuthGateway implements AuthGateway {
  int resetCalls = 0;

  @override
  Stream<firebase.User?> get authStateChanges => const Stream.empty();

  @override
  firebase.User? get currentUser => null;

  @override
  Future<void> requestPasswordReset(String email) async {
    resetCalls++;
  }

  @override
  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {}

  @override
  Future<AccountSession> loadCurrentAccount(firebase.User user) =>
      throw UnimplementedError();

  @override
  Future<AccountSession> register({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? phone,
  }) => throw UnimplementedError();

  @override
  Future<void> signIn({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<bool> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

void main() {
  test('AccountSession parses emailVerified flag', () {
    final verified = AccountSession.fromJson({
      'id': 'u1',
      'email': 'a@b.com',
      'displayName': 'Alice',
      'role': 'CANDIDATE',
      'status': 'ACTIVE',
      'emailVerified': true,
      'permissions': <String>[],
    });
    expect(verified.emailVerified, isTrue);

    final unverified = AccountSession.fromJson({
      'id': 'u2',
      'email': 'b@b.com',
      'displayName': 'Bob',
      'role': 'CANDIDATE',
      'status': 'ACTIVE',
      'permissions': <String>[],
    });
    expect(unverified.emailVerified, isFalse);
  });

  testWidgets('PasswordResetScreen shows resend cooldown and change-email action', (
    tester,
  ) async {
    final gateway = _FakeAuthGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authGatewayProvider.overrideWithValue(gateway)],
        child: const MaterialApp(home: PasswordResetScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField).first, 'user@example.com');
    await tester.tap(find.text('Gửi mã xác minh'));
    await tester.pumpAndSettle();

    expect(gateway.resetCalls, 1);
    expect(find.text('Gửi lại sau 60s'), findsOneWidget);
    expect(find.text('Đổi email khác'), findsOneWidget);

    await tester.ensureVisible(find.text('Đổi email khác'));
    await tester.tap(find.text('Đổi email khác'));
    await tester.pumpAndSettle();
    expect(find.text('Gửi mã xác minh'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/auth/auth_repository.dart';
import 'package:interngo_mobile/features/auth/auth_screens.dart';

class _FakeAuthGateway extends Fake implements AuthGateway {
  int googleSignInCalls = 0;

  @override
  Future<bool> signInWithGoogle() async {
    googleSignInCalls++;
    return true;
  }
}

void main() {
  testWidgets('Google sign-in opens onboarding for a new account', (
    tester,
  ) async {
    final auth = _FakeAuthGateway();
    final router = GoRouter(
      initialLocation: '/login?redirect=%2Fcandidate%2Fjobs%2Fjob-id%2Fapply',
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => SignInScreen(
            redirectLocation: state.uri.queryParameters['redirect'],
          ),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => Scaffold(
            body: Text(
              'Complete account setup: '
              '${state.uri.queryParameters['redirect'] ?? ''}',
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authGatewayProvider.overrideWithValue(auth)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.tap(find.text('Tiếp tục với Google'));
    await tester.pumpAndSettle();

    expect(auth.googleSignInCalls, 1);
    expect(
      find.text('Complete account setup: /candidate/jobs/job-id/apply'),
      findsOneWidget,
    );
  });
}

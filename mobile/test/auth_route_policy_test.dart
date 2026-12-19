import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_route_policy.dart';

AccountSession _account({
  UserRole role = UserRole.candidate,
  AccountStatus status = AccountStatus.active,
  Set<String> permissions = const {},
}) => AccountSession(
  id: 'user-1',
  email: 'user@example.test',
  displayName: 'Demo User',
  role: role,
  status: status,
  permissions: permissions,
);

String? _redirect({
  required String location,
  bool firebaseConfigured = true,
  bool initializationFailed = false,
  bool firebaseLoading = false,
  bool firebaseFailed = false,
  bool authenticated = false,
  bool accountLoading = false,
  bool accountFailed = false,
  AccountSession? account,
  String? redirectLocation,
}) => authRouteRedirect(
  location: location,
  firebaseConfigured: firebaseConfigured,
  initializationFailed: initializationFailed,
  firebaseLoading: firebaseLoading,
  firebaseFailed: firebaseFailed,
  authenticated: authenticated,
  accountLoading: accountLoading,
  accountFailed: accountFailed,
  account: account,
  redirectLocation: redirectLocation,
);

void main() {
  test('opens the job browser for an unauthenticated visitor', () {
    expect(_redirect(location: '/'), '/candidate');
    expect(_redirect(location: '/candidate'), isNull);
    expect(
      _redirect(
        location: '/candidate/jobs/40000000-0000-4000-8000-000000000001',
      ),
      isNull,
    );
  });

  test('routes a guest Apply request to login and retains the Job route', () {
    final redirect = _redirect(location: '/candidate/jobs/job-id/apply');

    expect(Uri.parse(redirect!).path, '/login');
    expect(
      Uri.parse(redirect).queryParameters['redirect'],
      '/candidate/jobs/job-id/apply',
    );
  });

  test('allows the public jobs page but protects a private Candidate page', () {
    expect(_redirect(location: '/candidate'), isNull);
    expect(_redirect(location: '/candidate/saved'), '/login');
  });

  test('keeps unauthenticated visitors on public authentication screens', () {
    final redirect = _redirect(location: '/reset-password');

    expect(redirect, isNull);
  });

  test('sends an authenticated Firebase identity without an InternGo account to registration', () {
    final redirect = _redirect(location: '/candidate', authenticated: true);

    expect(redirect, isNull);
    expect(
      _redirect(location: '/candidate/jobs/job-id/apply', authenticated: true),
      '/register?redirect=%2Fcandidate%2Fjobs%2Fjob-id%2Fapply',
    );
  });

  test(
    'keeps a newly authenticated Google identity on profile registration',
    () {
      expect(_redirect(location: '/register', authenticated: true), isNull);
    },
  );

  test('returns an authenticated Candidate to the pending Apply route', () {
    expect(
      _redirect(
        location: '/login',
        authenticated: true,
        account: _account(),
        redirectLocation: '/candidate/jobs/job-id/apply',
      ),
      '/candidate/jobs/job-id/apply',
    );
  });

  test('ignores external or non-Apply return locations', () {
    expect(
      _redirect(
        location: '/login',
        authenticated: true,
        account: _account(),
        redirectLocation: 'https://example.test',
      ),
      '/candidate',
    );
    expect(
      _redirect(
        location: '/login',
        authenticated: true,
        account: _account(),
        redirectLocation: '/admin/audit-logs',
      ),
      '/candidate',
    );
  });

  test('redirects a valid account to its server-assigned role home', () {
    final redirect = _redirect(
      location: '/candidate',
      authenticated: true,
      account: _account(role: UserRole.recruiter),
    );

    expect(redirect, '/recruiter');
  });

  test('allows a Candidate to open a nested Job detail route', () {
    final redirect = _redirect(
      location: '/candidate/jobs/40000000-0000-4000-8000-000000000001',
      authenticated: true,
      account: _account(),
    );

    expect(redirect, isNull);
  });

  test('allows a Candidate to open their profile', () {
    expect(
      _redirect(
        location: '/candidate/profile',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
  });

  test('allows a Candidate to apply and review their Applications', () {
    expect(
      _redirect(
        location: '/candidate/jobs/job-id/apply',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/candidate/applications/application-id',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
  });

  test('allows each active hiring role to open Interview routes', () {
    expect(
      _redirect(
        location: '/candidate/interviews/interview-id',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
    for (final location in [
      '/recruiter/interviews',
      '/recruiter/interviews/interview-id',
      '/recruiter/applications/application-id/interviews/new',
    ]) {
      expect(
        _redirect(
          location: location,
          authenticated: true,
          account: _account(role: UserRole.recruiter),
        ),
        isNull,
        reason: location,
      );
    }
  });

  test('allows a Candidate to open the report form and own-report list', () {
    expect(
      _redirect(
        location: '/candidate/jobs/job-id/report',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/candidate/jobs/reports',
        authenticated: true,
        account: _account(),
      ),
      isNull,
    );
  });

  test('allows an active Recruiter to open the shared Conversation routes', () {
    final redirect = _redirect(
      location: '/conversations/40000000-0000-4000-8000-000000000001',
      authenticated: true,
      account: _account(role: UserRole.recruiter),
    );

    expect(redirect, isNull);
  });

  test('allows a Recruiter to open Company and moderation notices', () {
    expect(
      _redirect(
        location: '/recruiter/company',
        authenticated: true,
        account: _account(role: UserRole.recruiter),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/recruiter/company/company-id/notices',
        authenticated: true,
        account: _account(role: UserRole.recruiter),
      ),
      isNull,
    );
  });

  test('allows a Recruiter to manage Jobs and review Applications', () {
    for (final location in [
      '/recruiter/jobs',
      '/recruiter/companies/company-id/jobs/new',
      '/recruiter/jobs/job-id/edit',
      '/recruiter/applications',
      '/recruiter/applications/application-id',
    ]) {
      expect(
        _redirect(
          location: location,
          authenticated: true,
          account: _account(role: UserRole.recruiter),
        ),
        isNull,
        reason: location,
      );
    }
  });

  test(
    'allows each hiring role to open its Application snapshot PDF route',
    () {
      expect(
        _redirect(
          location: '/candidate/applications/application-id/snapshot/file-id',
          authenticated: true,
          account: _account(),
        ),
        isNull,
      );
      expect(
        _redirect(
          location: '/recruiter/applications/application-id/snapshot/file-id',
          authenticated: true,
          account: _account(role: UserRole.recruiter),
        ),
        isNull,
      );
    },
  );

  test('allows any active role to open the Notifications inbox', () {
    final redirect = _redirect(
      location: '/notifications',
      authenticated: true,
      account: _account(role: UserRole.admin),
    );

    expect(redirect, isNull);
  });

  test('allows an Admin to open report moderation routes', () {
    expect(
      _redirect(
        location: '/admin/reports',
        authenticated: true,
        account: _account(role: UserRole.admin),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/admin/reports/report-id',
        authenticated: true,
        account: _account(role: UserRole.admin),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/admin/audit-logs',
        authenticated: true,
        account: _account(role: UserRole.admin),
      ),
      isNull,
    );
    expect(
      _redirect(
        location: '/admin/reports/report-id/conversations/conversation-id',
        authenticated: true,
        account: _account(role: UserRole.admin),
      ),
      isNull,
    );
  });

  test(
    'allows capability management only for an Admin with CAN_CREATE_ADMIN',
    () {
      expect(
        _redirect(
          location: '/admin/capabilities',
          authenticated: true,
          account: _account(role: UserRole.admin),
        ),
        '/admin',
      );
      expect(
        _redirect(
          location: '/admin/capabilities',
          authenticated: true,
          account: _account(
            role: UserRole.admin,
            permissions: const {'CAN_CREATE_ADMIN'},
          ),
        ),
        isNull,
      );
    },
  );

  test('redirects a Candidate away from another role’s nested routes', () {
    final redirect = _redirect(
      location: '/recruiter/jobs',
      authenticated: true,
      account: _account(),
    );

    expect(redirect, '/candidate');
  });

  test('denies a locked account route', () {
    final redirect = _redirect(
      location: '/admin',
      authenticated: true,
      account: _account(role: UserRole.admin, status: AccountStatus.locked),
    );

    expect(redirect, '/auth-error');
  });

  test('keeps configuration failure on the setup screen', () {
    final redirect = _redirect(location: '/login', firebaseConfigured: false);

    expect(redirect, '/');
  });
}

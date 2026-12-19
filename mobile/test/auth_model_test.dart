import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';

void main() {
  test('parses the backend role and maps it to its guarded home route', () {
    final account = AccountSession.fromJson({
      'id': 'candidate-1',
      'email': 'candidate@example.com',
      'displayName': 'Nguyen Van A',
      'role': 'CANDIDATE',
      'status': 'ACTIVE',
      'permissions': [],
    });

    expect(account.role, UserRole.candidate);
    expect(account.homePath, '/candidate');
  });

  test(
    'rejects an unknown server role instead of granting a default route',
    () {
      expect(
        () => AccountSession.fromJson({
          'id': 'user-1',
          'email': 'user@example.com',
          'displayName': 'User',
          'role': 'SUPER_ADMIN',
          'status': 'ACTIVE',
          'permissions': [],
        }),
        throwsFormatException,
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/admin/admin_operations_screen.dart';
import 'package:interngo_mobile/features/admin/admin_repository.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';

void main() {
  testWidgets(
    'Company transfer searches and displays Company and Recruiter details',
    (tester) async {
      final repository = _DirectoryRepository();
      await tester.pumpWidget(
        _app(repository, const AdminCompanyTransferScreen()),
      );

      expect(find.widgetWithText(FilledButton, 'Tìm công ty'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Tìm công ty'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('NovaTech Solutions'), findsOneWidget);
      expect(find.textContaining('Current Recruiter'), findsOneWidget);
      await tester.tap(find.text('NovaTech Solutions'));
      await tester.pump();
      expect(
        find.widgetWithText(FilledButton, 'Tìm nhà tuyển dụng'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Tìm nhà tuyển dụng'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Target Recruiter'), findsOneWidget);
      expect(find.text('Company ID'), findsNothing);
    },
  );

  testWidgets('Admin management shows Admin status and capability directory', (
    tester,
  ) async {
    final repository = _DirectoryRepository();
    await tester.pumpWidget(
      _app(repository, const AdminCapabilitiesScreen(), canCreateAdmin: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Danh sách Admin'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Tìm Admin'), findsOneWidget);
    expect(find.text('Authorized Admin'), findsOneWidget);
    expect(find.textContaining('CAN_CREATE_ADMIN: Đã cấp'), findsOneWidget);
    expect(find.textContaining('Trạng thái: Đang khóa'), findsOneWidget);
  });
}

Widget _app(
  _DirectoryRepository repository,
  Widget screen, {
  bool canCreateAdmin = false,
}) => ProviderScope(
  overrides: [
    firebaseIdTokenProvider.overrideWith((ref) async => 'test-admin-token'),
    authSessionProvider.overrideWith(
      (ref) async => AccountSession(
        id: 'admin-1',
        email: 'admin@example.test',
        displayName: 'Test Admin',
        role: UserRole.admin,
        status: AccountStatus.active,
        permissions: canCreateAdmin ? {'CAN_CREATE_ADMIN'} : const {},
      ),
    ),
    adminRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(home: screen),
);

class _DirectoryRepository extends AdminRepository {
  _DirectoryRepository() : super(ApiClient(baseUrl: ''));

  @override
  Future<ApiListResult> searchCompanies({
    required String token,
    String query = '',
    String? verificationStatus,
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'company-1',
        'name': 'NovaTech Solutions',
        'industryKey': 'TECHNOLOGY',
        'address': 'Ho Chi Minh City',
        'jobCount': 3,
        'currentRecruiter': {
          'id': 'recruiter-1',
          'displayName': 'Current Recruiter',
          'email': 'current@example.test',
          'status': 'ACTIVE',
        },
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 1},
  );

  @override
  Future<ApiListResult> searchRecruiters({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'recruiter-2',
        'displayName': 'Target Recruiter',
        'email': 'target@example.test',
        'status': 'ACTIVE',
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 1},
  );

  @override
  Future<ApiListResult> searchAdmins({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'admin-2',
        'displayName': 'Authorized Admin',
        'email': 'authorized@example.test',
        'status': 'ACTIVE',
        'canCreateAdmin': true,
      },
      {
        'id': 'admin-3',
        'displayName': 'Basic Admin',
        'email': 'basic@example.test',
        'status': 'LOCKED',
        'canCreateAdmin': false,
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 2},
  );
}

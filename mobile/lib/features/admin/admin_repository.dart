import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../auth/auth_providers.dart';

class AdminRepository {
  const AdminRepository(this._api);

  final ApiClient _api;

  Future<ApiListResult> searchCompanies({
    required String token,
    String query = '',
    String? verificationStatus,
    int page = 1,
    int pageSize = 20,
  }) => _api.getList(
    'v1/admin/companies',
    idToken: token,
    queryParameters: {
      'page': page,
      'pageSize': pageSize,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (verificationStatus != null && verificationStatus.isNotEmpty)
        'verificationStatus': verificationStatus,
    },
  );

  Future<Map<String, dynamic>> verifyCompany({
    required String token,
    required String companyId,
    required String decision,
    String? note,
  }) => _api.patchObject(
    'v1/admin/companies/$companyId/verification',
    idToken: token,
    body: {
      'status': decision,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    },
  );

  Future<Map<String, dynamic>> setRecruiterAccountStatus({
    required String token,
    required String userId,
    required String status,
    required String reason,
  }) => _api.patchObject(
    'v1/admin/recruiters/$userId/account-status',
    idToken: token,
    body: {'status': status, 'reason': reason.trim()},
  );

  Future<Map<String, dynamic>> analytics({required String token}) =>
      _api.getObject('v1/admin/analytics', idToken: token);

  Future<ApiListResult> searchRecruiters({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) => _search(
    'v1/admin/recruiters',
    token: token,
    query: query,
    page: page,
    pageSize: pageSize,
  );

  Future<ApiListResult> searchAdmins({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) => _search(
    'v1/admin/users',
    token: token,
    query: query,
    page: page,
    pageSize: pageSize,
  );

  Future<ApiListResult> _search(
    String path, {
    required String token,
    required String query,
    required int page,
    required int pageSize,
  }) => _api.getList(
    path,
    idToken: token,
    queryParameters: {
      'page': page,
      'pageSize': pageSize,
      if (query.trim().isNotEmpty) 'q': query.trim(),
    },
  );

  Future<Map<String, dynamic>> transferCompany({
    required String token,
    required String companyId,
    required String newRecruiterUserId,
    required String reason,
  }) => _api.postObject(
    'v1/admin/companies/$companyId/transfer',
    idToken: token,
    body: {'newRecruiterUserId': newRecruiterUserId, 'reason': reason.trim()},
  );

  Future<Map<String, dynamic>> createAdmin({
    required String token,
    required String email,
    required String reason,
  }) => _api.postObject(
    'v1/admin/users',
    idToken: token,
    body: {'email': email.trim(), 'reason': reason.trim()},
  );

  Future<void> setAdminCreationCapability({
    required String token,
    required String adminUserId,
    required bool granted,
    required String reason,
  }) => setAdminCapability(
    token: token,
    adminUserId: adminUserId,
    permission: 'CAN_CREATE_ADMIN',
    granted: granted,
    reason: reason,
  );

  Future<void> setAdminCapability({
    required String token,
    required String adminUserId,
    required String permission,
    required bool granted,
    required String reason,
  }) => _api.putEmpty(
    'v1/admin/permissions',
    idToken: token,
    body: {
      'adminUserId': adminUserId,
      'permission': permission,
      'granted': granted,
      'reason': reason.trim(),
    },
  );
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';

class CompanyRepository {
  const CompanyRepository(this._api);

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> mine({required String token}) =>
      _api.getItems('v1/companies', idToken: token);

  Future<Map<String, dynamic>> catalogs({required String token}) =>
      _api.getObject('v1/catalogs', idToken: token);

  Future<Map<String, dynamic>> create({
    required String token,
    required Map<String, Object?> body,
  }) => _api.postObject('v1/companies', idToken: token, body: body);

  Future<Map<String, dynamic>> update({
    required String token,
    required String companyId,
    required Map<String, Object?> body,
  }) => _api.patchObject('v1/companies/$companyId', idToken: token, body: body);

  Future<Map<String, dynamic>> uploadImage({
    required String token,
    required String companyId,
    required String purpose,
    required String filename,
    required List<int> bytes,
  }) => _api.postMultipartObject(
    'v1/files',
    idToken: token,
    fields: {'purpose': purpose, 'companyId': companyId},
    files: [MultipartFile.fromBytes(bytes, filename: filename)],
    fileField: 'file',
  );

  Future<List<Map<String, dynamic>>> moderationNotices({
    required String token,
    required String companyId,
    int page = 1,
  }) async {
    final result = await _api.getList(
      'v1/companies/$companyId/moderation-notices',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 20},
    );
    return result.items;
  }

  Future<Map<String, dynamic>> submitVerification({
    required String token,
    required String companyId,
    required String taxCode,
    String? note,
  }) => _api.postObject(
    'v1/companies/$companyId/verification',
    idToken: token,
    body: {
      'taxCode': taxCode,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    },
  );
}

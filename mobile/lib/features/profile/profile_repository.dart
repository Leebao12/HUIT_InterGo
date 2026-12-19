import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';

class ProfileRepository {
  const ProfileRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> profile({required String token}) =>
      _api.getObject('v1/candidate/profile', idToken: token);

  Future<Map<String, dynamic>> catalogs({required String token}) =>
      _api.getObject('v1/catalogs', idToken: token);

  Future<List<Map<String, dynamic>>> skills({required String token}) =>
      _api.getItems(
        'v1/skills',
        idToken: token,
        queryParameters: const {'limit': 100},
      );

  Future<Map<String, dynamic>> updateProfile({
    required String token,
    required Map<String, Object?> fields,
  }) => _api.patchObject('v1/candidate/profile', idToken: token, body: fields);

  Future<List<Map<String, dynamic>>> replaceEducations({
    required String token,
    required List<Map<String, Object?>> items,
  }) => _api.putItems(
    'v1/candidate/profile/educations',
    idToken: token,
    body: {'items': items},
  );

  Future<List<Map<String, dynamic>>> replaceExperiences({
    required String token,
    required List<Map<String, Object?>> items,
  }) => _api.putItems(
    'v1/candidate/profile/experiences',
    idToken: token,
    body: {'items': items},
  );

  Future<List<Map<String, dynamic>>> replaceSkills({
    required String token,
    required List<String> skillIds,
  }) => _api.putItems(
    'v1/candidate/profile/skills',
    idToken: token,
    body: {'skillIds': skillIds},
  );

  Future<List<Map<String, dynamic>>> replaceLinks({
    required String token,
    required List<Map<String, Object?>> items,
  }) => _api.putItems(
    'v1/candidate/profile/links',
    idToken: token,
    body: {'items': items},
  );

  Future<Map<String, dynamic>> uploadAvatar({
    required String token,
    required String filename,
    required List<int> bytes,
  }) => _api.postMultipartObject(
    'v1/files',
    idToken: token,
    fields: {'purpose': 'AVATAR'},
    files: [MultipartFile.fromBytes(bytes, filename: filename)],
    fileField: 'file',
  );

  Future<Map<String, dynamic>> uploadPrimaryCv({
    required String token,
    required String filename,
    required List<int> bytes,
  }) => _api.putMultipartObject(
    'v1/candidate/cv',
    idToken: token,
    fields: const {},
    files: [MultipartFile.fromBytes(bytes, filename: filename)],
  );

  Future<void> deletePrimaryCv({required String token}) =>
      _api.deleteEmpty('v1/candidate/cv', idToken: token);

  Future<Map<String, dynamic>> parseCv({
    required String token,
    String? rawText,
  }) => _api.postObject(
    'v1/candidate/profile/cv-parse',
    idToken: token,
    body: {
      if (rawText != null && rawText.trim().isNotEmpty)
        'text': rawText.trim(),
    },
  );
}

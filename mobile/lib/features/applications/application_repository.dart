import 'dart:typed_data';

import '../../core/network/api_client.dart';

class ApplicationRepository {
  const ApplicationRepository(this._api);

  final ApiClient _api;

  Future<ApiListResult> list({required String token}) => _api.getList(
    'v1/applications',
    idToken: token,
    queryParameters: const {'page': 1, 'pageSize': 50},
  );

  Future<Map<String, dynamic>> create({
    required String token,
    required String jobId,
    required String idempotencyKey,
    required String documentSource,
    required bool shareConsentAccepted,
    List<Map<String, dynamic>> screeningAnswers = const [],
  }) => _api.postObject(
    'v1/jobs/$jobId/applications',
    idToken: token,
    headers: {'Idempotency-Key': idempotencyKey},
    body: {
      'documentSource': documentSource,
      'shareConsentAccepted': shareConsentAccepted,
      if (screeningAnswers.isNotEmpty) 'screeningAnswers': screeningAnswers,
    },
  );

  Future<Map<String, dynamic>> detail({
    required String token,
    required String applicationId,
  }) => _api.getObject('v1/applications/$applicationId', idToken: token);

  Future<Map<String, dynamic>> snapshot({
    required String token,
    required String applicationId,
  }) =>
      _api.getObject('v1/applications/$applicationId/snapshot', idToken: token);

  Future<Uint8List> downloadSnapshotPdf({
    required String token,
    required String fileId,
  }) => _api.getBytes('v1/files/$fileId', idToken: token);

  Future<Map<String, dynamic>> open({
    required String token,
    required String applicationId,
  }) => _api.postObject(
    'v1/applications/$applicationId/open',
    idToken: token,
    body: const {},
  );

  Future<Map<String, dynamic>> withdraw({
    required String token,
    required String applicationId,
    required String reasonCode,
    String? reasonDetail,
  }) => _api.postObject(
    'v1/applications/$applicationId/withdraw',
    idToken: token,
    body: {
      'reasonCode': reasonCode,
      if (reasonDetail != null && reasonDetail.trim().isNotEmpty)
        'reasonDetail': reasonDetail.trim(),
    },
  );

  Future<Map<String, dynamic>> process({
    required String token,
    required String applicationId,
    required String status,
    String? reasonCode,
    String? reasonDetail,
  }) {
    final body = <String, Object?>{'status': status};
    if (reasonCode != null) body['reasonCode'] = reasonCode;
    final detail = reasonDetail?.trim();
    if (detail != null && detail.isNotEmpty) body['reasonDetail'] = detail;
    return _api.patchObject(
      'v1/applications/$applicationId',
      idToken: token,
      body: body,
    );
  }
}

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import 'report_models.dart';

class ReportEvidenceUpload {
  const ReportEvidenceUpload({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

class ReportsRepository {
  const ReportsRepository(this._api);

  final ApiClient _api;

  Future<ReportModel> submit({
    required String token,
    required String jobId,
    required String reasonCode,
    required String description,
    required String idempotencyKey,
    List<ReportEvidenceUpload> evidenceFiles = const [],
  }) async => ReportModel.fromJson(
    await _api.postMultipartObject(
      'v1/reports',
      idToken: token,
      fields: {
        'jobId': jobId,
        'reasonCode': reasonCode,
        'description': description,
      },
      files: evidenceFiles
          .map(
            (file) => MultipartFile.fromBytes(file.bytes, filename: file.name),
          )
          .toList(growable: false),
      fileField: 'evidenceFiles',
      headers: {'Idempotency-Key': idempotencyKey},
    ),
  );

  Future<List<ReportModel>> mine({required String token, int page = 1}) async {
    final result = await _api.getList(
      'v1/reports/mine',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 20},
    );
    return result.items.map(ReportModel.fromJson).toList(growable: false);
  }

  Future<List<ReportModel>> adminQueue({
    required String token,
    int page = 1,
    String? status,
  }) async {
    final queryParameters = <String, Object?>{'page': page, 'pageSize': 20};
    if (status != null) queryParameters['status'] = status;
    final result = await _api.getList(
      'v1/admin/reports',
      idToken: token,
      queryParameters: queryParameters,
    );
    return result.items.map(ReportModel.fromJson).toList(growable: false);
  }

  Future<ReportModel> adminDetail({
    required String token,
    required String reportId,
  }) async => ReportModel.fromJson(
    await _api.getObject('v1/admin/reports/$reportId', idToken: token),
  );

  Future<Map<String, dynamic>> caseConversation({
    required String token,
    required String caseId,
    required String conversationId,
    required String supportReason,
  }) => _api.getObject(
    'v1/admin/cases/$caseId/conversations/$conversationId',
    idToken: token,
    queryParameters: {'reason': supportReason},
  );

  Future<void> beginReview({required String token, required String reportId}) =>
      _api.postEmpty('v1/admin/reports/$reportId/review', idToken: token);

  Future<void> resolve({
    required String token,
    required String reportId,
    required String moderationReason,
    required String publishedReason,
    required List<String> actions,
    String? moderationReasonDetail,
  }) async {
    await _api.postObject(
      'v1/admin/reports/$reportId/resolve',
      idToken: token,
      body: {
        'moderationReason': moderationReason,
        if (moderationReasonDetail != null && moderationReasonDetail.isNotEmpty)
          'moderationReasonDetail': moderationReasonDetail,
        'actions': actions,
        'publishedReason': publishedReason,
      },
    );
  }

  Future<void> dismiss({
    required String token,
    required String reportId,
    required String reason,
  }) => _api.postEmpty(
    'v1/admin/reports/$reportId/dismiss',
    idToken: token,
    body: {'reason': reason},
  );

  Future<List<int>> evidence({
    required String token,
    required String fileId,
    required String supportReason,
  }) => _api.getBytes(
    'v1/files/$fileId',
    idToken: token,
    queryParameters: {'reason': supportReason},
  );
}

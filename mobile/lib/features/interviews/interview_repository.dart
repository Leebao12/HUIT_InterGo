import '../../core/network/api_client.dart';

class InterviewRepository {
  const InterviewRepository(this._api);

  final ApiClient _api;

  Future<ApiListResult> list({required String token}) => _api.getList(
    'v1/interviews',
    idToken: token,
    queryParameters: const {'page': 1, 'pageSize': 50},
  );

  Future<Map<String, dynamic>> detail({
    required String token,
    required String interviewId,
  }) => _api.getObject('v1/interviews/$interviewId', idToken: token);

  Future<Map<String, dynamic>> schedule({
    required String token,
    required String applicationId,
    required DateTime start,
    required DateTime end,
    String? modeKey,
    String? locationOrLink,
  }) {
    _requireFutureStart(start);
    return _api.postObject(
      'v1/applications/$applicationId/interviews',
      idToken: token,
      body: {
        'scheduledStart': start.toUtc().toIso8601String(),
        'scheduledEnd': end.toUtc().toIso8601String(),
        if (modeKey != null && modeKey.trim().isNotEmpty)
          'modeKey': modeKey.trim(),
        if (locationOrLink != null && locationOrLink.trim().isNotEmpty)
          'locationOrLink': locationOrLink.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> confirm({
    required String token,
    required String interviewId,
  }) => _api.postObject(
    'v1/interviews/$interviewId/confirm',
    idToken: token,
    body: const {},
  );

  Future<Map<String, dynamic>> requestReschedule({
    required String token,
    required String interviewId,
    required DateTime start,
    required DateTime end,
    required String reasonCode,
    String? reasonDetail,
  }) {
    _requireFutureStart(start);
    return _api.postObject(
      'v1/interviews/$interviewId/reschedule-requests',
      idToken: token,
      body: {
        'proposedStart': start.toUtc().toIso8601String(),
        'proposedEnd': end.toUtc().toIso8601String(),
        'reasonCode': reasonCode,
        if (reasonDetail != null && reasonDetail.trim().isNotEmpty)
          'reasonDetail': reasonDetail.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> acceptReschedule({
    required String token,
    required String interviewId,
  }) => _api.postObject(
    'v1/interviews/$interviewId/reschedule-requests/accept',
    idToken: token,
    body: const {},
  );

  Future<Map<String, dynamic>> changeSchedule({
    required String token,
    required String interviewId,
    required DateTime start,
    required DateTime end,
  }) {
    _requireFutureStart(start);
    return _api.postObject(
      'v1/interviews/$interviewId/change-schedule',
      idToken: token,
      body: {
        'scheduledStart': start.toUtc().toIso8601String(),
        'scheduledEnd': end.toUtc().toIso8601String(),
      },
    );
  }

  Future<Map<String, dynamic>> cancel({
    required String token,
    required String interviewId,
    required String reasonCode,
    String? reasonDetail,
  }) => _api.postObject(
    'v1/interviews/$interviewId/cancel',
    idToken: token,
    body: {
      'reasonCode': reasonCode,
      if (reasonDetail != null && reasonDetail.trim().isNotEmpty)
        'reasonDetail': reasonDetail.trim(),
    },
  );

  Future<Map<String, dynamic>> attendance({
    required String token,
    required String interviewId,
    required String outcome,
    String? reasonCode,
    String? reasonDetail,
  }) {
    final body = <String, Object?>{'outcome': outcome};
    if (reasonCode != null) body['reasonCode'] = reasonCode;
    final detail = reasonDetail?.trim();
    if (detail != null && detail.isNotEmpty) body['reasonDetail'] = detail;
    return _api.postObject(
      'v1/interviews/$interviewId/attendance',
      idToken: token,
      body: body,
    );
  }

  Future<Map<String, dynamic>> submitEvaluation({
    required String token,
    required String interviewId,
    required Map<String, Object?> scores,
  }) => _api.putObject(
    'v1/interviews/$interviewId/evaluation',
    idToken: token,
    body: scores,
  );

  Future<Map<String, dynamic>> evaluation({
    required String token,
    required String interviewId,
  }) => _api.getObject('v1/interviews/$interviewId/evaluation', idToken: token);

  Future<List<Map<String, dynamic>>> internalNotes({
    required String token,
    required String interviewId,
  }) => _api.getItems(
    'v1/interviews/$interviewId/internal-notes',
    idToken: token,
  );

  Future<Map<String, dynamic>> addInternalNote({
    required String token,
    required String interviewId,
    required String text,
  }) => _api.postObject(
    'v1/interviews/$interviewId/internal-notes',
    idToken: token,
    body: {'text': text},
  );
}

void _requireFutureStart(DateTime start) {
  if (!start.isAfter(DateTime.now())) {
    throw const ApiFailure(code: 'INTERVIEW_STATE_INVALID', statusCode: 409);
  }
}

import '../../core/network/api_client.dart';
import 'job_models.dart';

class JobsRepository {
  const JobsRepository(this._api);

  final ApiClient _api;

  Future<JobPageModel> browse({
    String? token,
    String? query,
    String? industry,
    String? location,
    String? jobType,
    String? workMode,
    num? salaryMin,
    String sort = 'newest',
    int page = 1,
  }) async {
    final result = await _api.getList(
      'v1/jobs',
      idToken: token,
      queryParameters: {
        'page': page,
        'pageSize': 20,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (industry != null && industry.isNotEmpty) 'industry': industry,
        if (location != null && location.trim().isNotEmpty)
          'location': location.trim(),
        if (jobType != null && jobType.isNotEmpty) 'jobType': jobType,
        if (workMode != null && workMode.isNotEmpty) 'workMode': workMode,
        if (salaryMin != null && salaryMin > 0) 'salaryMin': salaryMin,
        if (sort != 'newest') 'sort': sort,
      },
    );
    return JobPageModel.fromApi(result);
  }

  Future<JobPageModel> recommendations({
    required String token,
    int page = 1,
  }) async {
    final result = await _api.getList(
      'v1/jobs/recommendations',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 20},
    );
    return JobPageModel.fromApi(result);
  }

  Future<JobPageModel> saved({required String token, int page = 1}) async {
    final result = await _api.getList(
      'v1/saved-jobs',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 20},
    );
    return JobPageModel.fromApi(result);
  }

  Future<JobCardModel> detail({String? token, required String jobId}) async =>
      JobCardModel.fromJson(
        await _api.getObject(
          token == null ? 'v1/public/jobs/$jobId' : 'v1/jobs/$jobId',
          idToken: token,
        ),
      );

  Future<void> save({required String token, required String jobId}) =>
      _api.putEmpty('v1/jobs/$jobId/save', idToken: token);

  Future<void> unsave({required String token, required String jobId}) =>
      _api.deleteEmpty('v1/jobs/$jobId/save', idToken: token);

  Future<ApiListResult> companyJobs({
    required String token,
    required String companyId,
    int page = 1,
  }) => _api.getList(
    'v1/companies/$companyId/jobs',
    idToken: token,
    queryParameters: {'page': page, 'pageSize': 20},
  );

  Future<Map<String, dynamic>> ownedDetail({
    required String token,
    required String jobId,
  }) => _api.getObject('v1/jobs/$jobId', idToken: token);

  Future<Map<String, dynamic>> createDraft({
    required String token,
    required Map<String, Object?> body,
  }) => _api.postObject('v1/jobs', idToken: token, body: body);

  Future<Map<String, dynamic>> updateOwnedJob({
    required String token,
    required String jobId,
    required Map<String, Object?> body,
  }) => _api.patchObject('v1/jobs/$jobId', idToken: token, body: body);

  Future<Map<String, dynamic>> publish({
    required String token,
    required String jobId,
  }) =>
      _api.postObject('v1/jobs/$jobId/publish', idToken: token, body: const {});

  Future<Map<String, dynamic>> transitionLifecycle({
    required String token,
    required String jobId,
    required String action,
  }) => _api.patchObject(
    'v1/jobs/$jobId/lifecycle',
    idToken: token,
    body: {'action': action},
  );

  Future<List<Map<String, dynamic>>> skills({required String token}) =>
      _api.getItems(
        'v1/skills',
        idToken: token,
        queryParameters: const {'limit': 100},
      );

  Future<Map<String, dynamic>> publicBrowseCatalogs() =>
      _api.getObject('v1/public/catalogs');

  Future<Map<String, dynamic>> catalogs({required String token}) =>
      _api.getObject('v1/catalogs', idToken: token);

  Future<List<Map<String, dynamic>>> jobAlerts({required String token}) =>
      _api.getItems('v1/job-alerts', idToken: token);

  Future<Map<String, dynamic>> createJobAlert({
    required String token,
    String? keyword,
    String? industryKey,
    String? location,
    String? workModeKey,
    String? jobTypeKey,
    int? salaryMin,
  }) => _api.postObject(
    'v1/job-alerts',
    idToken: token,
    body: {
      if (keyword != null && keyword.trim().isNotEmpty)
        'keyword': keyword.trim(),
      if (industryKey != null && industryKey.isNotEmpty)
        'industryKey': industryKey,
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      if (workModeKey != null && workModeKey.isNotEmpty)
        'workModeKey': workModeKey,
      if (jobTypeKey != null && jobTypeKey.isNotEmpty)
        'jobTypeKey': jobTypeKey,
      if (salaryMin != null && salaryMin > 0) 'salaryMin': salaryMin,
    },
  );

  Future<void> deleteJobAlert({
    required String token,
    required String alertId,
  }) => _api.deleteEmpty('v1/job-alerts/$alertId', idToken: token);

  Future<Map<String, dynamic>> recruiterAnalytics({required String token}) =>
      _api.getObject('v1/recruiter/analytics', idToken: token);

  Future<List<Map<String, dynamic>>> searchCandidates({
    required String token,
    String? keyword,
    bool openToWorkOnly = true,
  }) => _api.getItems(
    'v1/recruiter/candidates',
    idToken: token,
    queryParameters: {
      if (keyword != null && keyword.trim().isNotEmpty) 'q': keyword.trim(),
      'openToWorkOnly': openToWorkOnly,
    },
  );

  Future<Map<String, dynamic>> inviteCandidate({
    required String token,
    required String candidateUserId,
    required String jobId,
    String? message,
  }) => _api.postObject(
    'v1/recruiter/candidates/$candidateUserId/invite',
    idToken: token,
    body: {
      'jobId': jobId,
      if (message != null && message.trim().isNotEmpty)
        'message': message.trim(),
    },
  );
}

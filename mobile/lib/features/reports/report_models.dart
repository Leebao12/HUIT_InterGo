class ReportModel {
  const ReportModel({
    required this.id,
    required this.jobId,
    required this.reasonCode,
    required this.description,
    required this.status,
    required this.submittedAt,
    this.publishedReason,
    this.reporterUserId,
    this.caseConversationId,
    this.evidence = const [],
    this.resolutionActions = const [],
  });

  final String id;
  final String jobId;
  final String reasonCode;
  final String description;
  final String status;
  final DateTime submittedAt;
  final String? publishedReason;
  final String? reporterUserId;
  final String? caseConversationId;
  final List<Map<String, dynamic>> evidence;
  final List<String> resolutionActions;

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    final evidenceValue = json['evidence'];
    final actionValue = json['resolutionActions'];
    return ReportModel(
      id: json['id'] as String,
      jobId: json['jobId'] as String,
      reasonCode: json['reasonCode'] as String,
      description: json['description'] as String,
      status: json['status'] as String,
      submittedAt: DateTime.parse(json['submittedAt'] as String),
      publishedReason: json['publishedReason'] as String?,
      reporterUserId: json['reporterUserId'] as String?,
      caseConversationId: json['caseConversationId'] as String?,
      evidence: evidenceValue is List
          ? evidenceValue
                .whereType<Map>()
                .map((value) => Map<String, dynamic>.from(value))
                .toList(growable: false)
          : const [],
      resolutionActions: actionValue is List
          ? actionValue.whereType<String>().toList(growable: false)
          : const [],
    );
  }

  String get reasonLabel => switch (reasonCode) {
    'FAKE_JOB' => 'Tin tuyển dụng giả mạo',
    'MISLEADING_INFO' => 'Thông tin gây hiểu nhầm',
    'INAPPROPRIATE_CONTENT' => 'Nội dung không phù hợp',
    'OTHER' => 'Lý do khác',
    _ => reasonCode,
  };

  String get statusLabel => switch (status) {
    'SUBMITTED' => 'Đã gửi',
    'REVIEWING' => 'Đang xem xét',
    'RESOLVED' => 'Đã xử lý',
    'DISMISSED' => 'Đã đóng',
    _ => status,
  };
}

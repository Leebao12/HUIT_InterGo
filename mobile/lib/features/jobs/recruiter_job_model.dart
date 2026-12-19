import 'job_models.dart';

class RecruiterJobModel {
  const RecruiterJobModel({
    required this.id,
    required this.title,
    required this.status,
    required this.moderationStatus,
    required this.applicationDeadline,
    required this.description,
    required this.requirements,
    required this.skillIds,
    this.benefits,
    this.educationRequirementKey,
    this.jobTypeKey,
    this.workModeKey,
    this.location,
    this.viewCount = 0,
    this.screeningQuestions = const [],
  });

  final String id;
  final String title;
  final String status;
  final String moderationStatus;
  final DateTime applicationDeadline;
  final String description;
  final String requirements;
  final List<String> skillIds;
  final String? benefits;
  final String? educationRequirementKey;
  final String? jobTypeKey;
  final String? workModeKey;
  final String? location;
  final int viewCount;
  final List<ScreeningQuestionModel> screeningQuestions;

  factory RecruiterJobModel.fromJson(Map<String, dynamic> json) {
    final skillIds = json['skillIds'];
    final rawQuestions = json['screeningQuestions'];
    return RecruiterJobModel(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      status: json['status'] as String,
      moderationStatus: json['moderationStatus'] as String,
      applicationDeadline: DateTime.parse(
        json['applicationDeadline'] as String,
      ),
      description: json['description'] as String? ?? '',
      requirements: json['requirements'] as String? ?? '',
      skillIds: skillIds is List
          ? skillIds.whereType<String>().toList(growable: false)
          : const [],
      benefits: json['benefits'] as String?,
      educationRequirementKey: json['educationRequirementKey'] as String?,
      jobTypeKey: json['jobTypeKey'] as String?,
      workModeKey: json['workModeKey'] as String?,
      location: json['location'] as String?,
      viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
      screeningQuestions: rawQuestions is List
          ? rawQuestions
                .whereType<Map<String, dynamic>>()
                .map(ScreeningQuestionModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }

  String get statusLabel => switch (status) {
    'DRAFT' => 'Bản nháp',
    'ACTIVE' => 'Đang tuyển',
    'PAUSED' => 'Tạm dừng',
    'CLOSED' => 'Đã đóng',
    'EXPIRED' => 'Hết hạn',
    _ => status,
  };
}

import '../../core/network/api_client.dart';

class ScreeningQuestionModel {
  const ScreeningQuestionModel({
    required this.id,
    required this.question,
    this.required = false,
  });

  final String id;
  final String question;
  final bool required;

  factory ScreeningQuestionModel.fromJson(Map<String, dynamic> json) =>
      ScreeningQuestionModel(
        id: json['id'] as String? ?? '',
        question: json['question'] as String? ?? '',
        required: json['required'] == true,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'question': question,
    'required': required,
  };
}

class JobCardModel {
  const JobCardModel({
    required this.id,
    required this.companyName,
    required this.title,
    required this.description,
    required this.requirements,
    required this.location,
    required this.jobTypeKey,
    required this.workModeKey,
    required this.salaryMinimum,
    required this.salaryMaximum,
    required this.salaryPeriodKey,
    required this.applicationDeadline,
    required this.skills,
    this.companyVerificationStatus = 'UNVERIFIED',
    this.companyLogoFileId,
    this.companyCoverFileId,
    this.viewCount = 0,
    this.screeningQuestions = const [],
    this.matchReasons = const [],
    this.isSaved,
  });

  final String id;
  final String companyName;
  final String title;
  final String description;
  final String requirements;
  final String? location;
  final String? jobTypeKey;
  final String? workModeKey;
  final double? salaryMinimum;
  final double? salaryMaximum;
  final String? salaryPeriodKey;
  final DateTime applicationDeadline;
  final List<String> skills;
  final String companyVerificationStatus;
  final String? companyLogoFileId;
  final String? companyCoverFileId;
  final int viewCount;
  final List<ScreeningQuestionModel> screeningQuestions;
  final List<String> matchReasons;
  final bool? isSaved;

  JobCardModel copyWith({List<String>? matchReasons, bool? isSaved}) =>
      JobCardModel(
        id: id,
        companyName: companyName,
        title: title,
        description: description,
        requirements: requirements,
        location: location,
        jobTypeKey: jobTypeKey,
        workModeKey: workModeKey,
        salaryMinimum: salaryMinimum,
        salaryMaximum: salaryMaximum,
        salaryPeriodKey: salaryPeriodKey,
        applicationDeadline: applicationDeadline,
        skills: skills,
        companyVerificationStatus: companyVerificationStatus,
        companyLogoFileId: companyLogoFileId,
        companyCoverFileId: companyCoverFileId,
        viewCount: viewCount,
        screeningQuestions: screeningQuestions,
        matchReasons: matchReasons ?? this.matchReasons,
        isSaved: isSaved ?? this.isSaved,
      );

  bool get isCompanyVerified => companyVerificationStatus == 'VERIFIED';

  String get displayTitle =>
      stripBracketedMetadata(title, fallback: 'Vị trí đang tuyển');

  String get displayCompanyName =>
      stripBracketedMetadata(companyName, fallback: 'Doanh nghiệp');

  factory JobCardModel.fromJson(Map<String, dynamic> json) {
    final company = json['company'];
    final skills = json['skills'];
    final matchReasons = json['matchReasons'];
    final deadline = DateTime.tryParse(
      json['applicationDeadline'] as String? ?? '',
    );
    if (json['id'] is! String ||
        json['title'] is! String ||
        json['description'] is! String ||
        json['requirements'] is! String ||
        deadline == null) {
      throw const FormatException('Thông tin công việc không đầy đủ.');
    }
    final companyMap = company is Map
        ? Map<String, dynamic>.from(company)
        : const <String, dynamic>{};
    final skillNames = skills is List
        ? skills
              .whereType<Map>()
              .map((skill) => skill['name'])
              .whereType<String>()
              .toList(growable: false)
        : <String>[];

    return JobCardModel(
      id: json['id'] as String,
      companyName: companyMap['name'] as String? ?? 'Doanh nghiệp',
      title: json['title'] as String,
      description: json['description'] as String,
      requirements: json['requirements'] as String,
      location: json['location'] as String?,
      jobTypeKey: json['jobTypeKey'] as String?,
      workModeKey: json['workModeKey'] as String?,
      salaryMinimum: _number(json['salaryMin']),
      salaryMaximum: _number(json['salaryMax']),
      salaryPeriodKey: json['salaryPeriodKey'] as String?,
      applicationDeadline: deadline,
      skills: skillNames,
      companyVerificationStatus:
          companyMap['verificationStatus'] as String? ?? 'UNVERIFIED',
      companyLogoFileId: companyMap['logoFileId'] as String?,
      companyCoverFileId: companyMap['coverFileId'] as String?,
      viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
      screeningQuestions: (json['screeningQuestions'] as List? ?? const [])
          .whereType<Map>()
          .map((q) => ScreeningQuestionModel.fromJson(Map<String, dynamic>.from(q)))
          .where((q) => q.id.isNotEmpty && q.question.isNotEmpty)
          .toList(growable: false),
      matchReasons: matchReasons is List
          ? matchReasons.whereType<String>().toList(growable: false)
          : const [],
      isSaved: json['isSaved'] is bool ? json['isSaved'] as bool : null,
    );
  }

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : null;

  String get salaryLabel {
    if (salaryMinimum == null && salaryMaximum == null) return 'Thỏa thuận';
    final lower = salaryMinimum == null ? null : _formatMoney(salaryMinimum!);
    final upper = salaryMaximum == null ? null : _formatMoney(salaryMaximum!);
    if (lower != null && upper != null) return '$lower – $upper đồng';
    return '${lower ?? upper} đồng';
  }

  static String _formatMoney(double value) {
    final absolute = value.abs();
    final formatted = absolute == absolute.roundToDouble()
        ? absolute.toStringAsFixed(0)
        : absolute.toStringAsFixed(1);
    final parts = formatted.split('.');
    final groupedInteger = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final sign = value.isNegative ? '-' : '';
    return parts.length == 1
        ? '$sign$groupedInteger'
        : '$sign$groupedInteger,${parts[1]}';
  }
}

String stripBracketedMetadata(String value, {String fallback = ''}) {
  final cleaned = value
      .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

class JobPageModel {
  const JobPageModel({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<JobCardModel> items;
  final int page;
  final int pageSize;
  final int total;

  factory JobPageModel.fromApi(ApiListResult result) => JobPageModel(
    items: result.items.map(JobCardModel.fromJson).toList(growable: false),
    page: _int(result.meta['page'], 1),
    pageSize: _int(result.meta['pageSize'], 20),
    total: _int(result.meta['total'], 0),
  );

  static int _int(Object? value, int fallback) =>
      value is num ? value.toInt() : fallback;
}

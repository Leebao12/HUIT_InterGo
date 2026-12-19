@Tags(['screenshot'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase;

import 'package:interngo_mobile/app/theme.dart';
import 'package:interngo_mobile/core/config/build_environment.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/admin/admin_audit_screen.dart';
import 'package:interngo_mobile/features/admin/admin_operations_screen.dart';
import 'package:interngo_mobile/features/admin/admin_repository.dart';
import 'package:interngo_mobile/features/applications/application_screens.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/auth/auth_repository.dart';
import 'package:interngo_mobile/features/auth/auth_screens.dart';
import 'package:interngo_mobile/features/chat/chat_models.dart';
import 'package:interngo_mobile/features/chat/chat_providers.dart';
import 'package:interngo_mobile/features/chat/chat_repository.dart';
import 'package:interngo_mobile/features/chat/chat_thread_screen.dart';
import 'package:interngo_mobile/features/chat/conversation_list_screen.dart';
import 'package:interngo_mobile/features/company/company_providers.dart';
import 'package:interngo_mobile/features/company/company_repository.dart';
import 'package:interngo_mobile/features/company/company_screens.dart';
import 'package:interngo_mobile/features/diagnostics/diagnostic_screen.dart';
import 'package:interngo_mobile/features/interviews/interview_providers.dart';
import 'package:interngo_mobile/features/interviews/interview_repository.dart';
import 'package:interngo_mobile/features/interviews/interview_screens.dart';
import 'package:interngo_mobile/features/jobs/candidate_jobs_screen.dart';
import 'package:interngo_mobile/features/jobs/job_models.dart';
import 'package:interngo_mobile/features/jobs/jobs_providers.dart';
import 'package:interngo_mobile/features/jobs/jobs_repository.dart';
import 'package:interngo_mobile/features/jobs/recruiter_job_screens.dart';
import 'package:interngo_mobile/features/notifications/notification_models.dart';
import 'package:interngo_mobile/features/notifications/notification_providers.dart';
import 'package:interngo_mobile/features/notifications/notifications_repository.dart';
import 'package:interngo_mobile/features/notifications/notifications_screen.dart';
import 'package:interngo_mobile/features/profile/candidate_profile_screen.dart';
import 'package:interngo_mobile/features/profile/profile_providers.dart';
import 'package:interngo_mobile/features/profile/profile_repository.dart';
import 'package:interngo_mobile/features/reports/report_models.dart';
import 'package:interngo_mobile/features/reports/report_screens.dart';
import 'package:interngo_mobile/features/reports/reports_providers.dart';
import 'package:interngo_mobile/features/reports/reports_repository.dart';

class _FakeFirebaseUser extends Fake implements firebase.User {
  @override
  String get uid => 'user-123';
  @override
  String? get email => 'sinhvien@interngo.vn';
  @override
  String? get displayName => 'Nguyễn Văn An';
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'fake-token';
}

class _MockAuthGateway extends Fake implements AuthGateway {
  @override
  firebase.User? get currentUser => null;

  @override
  Stream<firebase.User?> get authStateChanges => const Stream.empty();

  @override
  Future<AccountSession> loadCurrentAccount(firebase.User user) async => AccountSession(
    id: 'cand-1',
    email: 'sinhvien.an@interngo.vn',
    displayName: 'Nguyễn Văn An',
    role: UserRole.candidate,
    status: AccountStatus.active,
    permissions: const {},
  );
}

Future<void> loadCustomFonts() async {
  final fontFiles = {
    'BeVietnamPro-Regular.ttf': FontWeight.w400,
    'BeVietnamPro-Medium.ttf': FontWeight.w500,
    'BeVietnamPro-SemiBold.ttf': FontWeight.w600,
    'BeVietnamPro-Bold.ttf': FontWeight.w700,
  };

  for (final family in ['BeVietnamPro', 'Roboto', 'sans-serif', 'Ahem']) {
    final loader = FontLoader(family);
    for (final file in fontFiles.keys) {
      final bytes = await File('assets/fonts/$file').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  final iconFile = File('E:/Program/Flutter/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (iconFile.existsSync()) {
    final iconBytes = await iconFile.readAsBytes();
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(Future.value(ByteData.sublistView(iconBytes)));
    await iconLoader.load();
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String filename) async {
  await tester.runAsync(() async {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      debugPrint('Warning: boundary is null for $filename');
      return;
    }
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    final file = File('../docs/baocaolan2/screenshots/$filename');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes);
    debugPrint('Generated: $filename (${file.lengthSync()} bytes)');
  });
}

// ----------------- MOCK REPOSITORIES -----------------

class _MockJobsRepo extends Fake implements JobsRepository {
  @override
  Future<Map<String, dynamic>> publicBrowseCatalogs() async => {
    'industries': [
      {'key': 'IT', 'name': 'Công nghệ thông tin'},
      {'key': 'MARKETING', 'name': 'Marketing & Truyền thông'},
      {'key': 'FINANCE', 'name': 'Tài chính - Ngân hàng'},
      {'key': 'DESIGN', 'name': 'Thiết kế đồ họa / UI-UX'},
    ],
    'workModes': [
      {'key': 'HYBRID', 'name': 'Linh hoạt (Hybrid)'},
      {'key': 'ONSITE', 'name': 'Tại văn phòng (On-site)'},
      {'key': 'REMOTE', 'name': 'Từ xa (Remote)'},
    ],
    'jobTypes': [
      {'key': 'INTERNSHIP', 'name': 'Thực tập sinh'},
      {'key': 'FRESHER', 'name': 'Fresher / Mới tốt nghiệp'},
    ],
  };

  final _sampleJobs = [
    JobCardModel(
      id: 'job-1',
      companyName: 'FPT Software Academy',
      title: 'Thực tập sinh Lập trình Flutter Mobile (Internship)',
      description: 'Tham gia dự án phát triển ứng dụng di động tuyển dụng thế hệ mới bằng Flutter & Dart, tích hợp REST API và Socket.IO realtime.',
      requirements: 'Sinh viên năm 3-4 chuyên ngành CNTT, nắm vững OOP, Dart/Flutter cơ bản, tinh thần trách nhiệm cao.',
      location: 'Quận 9, TP. Thủ Đức, TP. Hồ Chí Minh',
      jobTypeKey: 'Thực tập sinh',
      workModeKey: 'Hybrid',
      salaryMinimum: 5000000,
      salaryMaximum: 8000000,
      salaryPeriodKey: 'Tháng',
      applicationDeadline: DateTime(2026, 12, 31),
      skills: ['Flutter', 'Dart', 'Git', 'REST API'],
      matchReasons: ['Trùng khớp kỹ năng Flutter, Dart', 'Phù hợp địa điểm TP.HCM'],
    ),
    JobCardModel(
      id: 'job-2',
      companyName: 'VNG Corporation - ZaloPay Team',
      title: 'Fresher Backend Node.js / TypeScript',
      description: 'Xây dựng dịch vụ vi mô (Microservices), thiết kế database PostgreSQL, tối ưu hiệu năng cơ sở dữ liệu và xử lý hàng triệu giao dịch mỗi ngày.',
      requirements: 'Có kiến thức vững về Node.js, Express, SQL/Prisma ORM, hiểu biết về Docker và CI/CD là lợi thế.',
      location: 'Khu chế xuất Tân Thuận, Quận 7, TP.HCM',
      jobTypeKey: 'Fresher',
      workModeKey: 'Onsite',
      salaryMinimum: 8000000,
      salaryMaximum: 12000000,
      salaryPeriodKey: 'Tháng',
      applicationDeadline: DateTime(2026, 11, 30),
      skills: ['Node.js', 'TypeScript', 'PostgreSQL', 'Docker'],
      matchReasons: ['Trùng khớp kỹ năng Node.js, PostgreSQL'],
    ),
  ];

  @override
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
  }) async => JobPageModel(
    items: _sampleJobs,
    page: 1,
    pageSize: 20,
    total: 2,
  );

  @override
  Future<JobPageModel> saved({required String token, int page = 1}) async => JobPageModel(
    items: [_sampleJobs.first],
    page: 1,
    pageSize: 20,
    total: 1,
  );

  @override
  Future<JobPageModel> recommendations({required String token, int page = 1}) async => JobPageModel(
    items: _sampleJobs,
    page: 1,
    pageSize: 20,
    total: 2,
  );

  @override
  Future<JobCardModel> detail({String? token, required String jobId}) async => _sampleJobs.first;

  @override
  Future<ApiListResult> companyJobs({
    required String token,
    required String companyId,
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'job-1',
        'title': 'Thực tập sinh Lập trình Flutter Mobile',
        'status': 'ACTIVE',
        'jobTypeKey': 'INTERNSHIP',
        'workModeKey': 'HYBRID',
        'location': 'TP. Hồ Chí Minh',
        'applicationDeadline': '2026-12-31T23:59:59.000Z',
        'applicantCount': 12,
      },
      {
        'id': 'job-2',
        'title': 'Thực tập sinh Thiết kế UI/UX',
        'status': 'DRAFT',
        'jobTypeKey': 'INTERNSHIP',
        'workModeKey': 'REMOTE',
        'location': 'Toàn quốc',
        'applicationDeadline': '2026-11-15T23:59:59.000Z',
        'applicantCount': 0,
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 2},
  );
}

class _MockProfileRepo extends Fake implements ProfileRepository {
  @override
  Future<Map<String, dynamic>> profile({required String token}) async => {
    'fullName': 'Nguyễn Văn An',
    'email': 'sinhvien.an@interngo.vn',
    'phone': '0912345678',
    'introduction': 'Sinh viên năm 4 khoa Công nghệ Thông tin, đam mê phát triển ứng dụng di động Flutter và hệ thống backend Node.js.',
    'desiredLocation': 'TP. Hồ Chí Minh',
    'desiredIndustryKey': 'IT',
    'desiredEducationKey': 'UNIVERSITY',
    'desiredJobTypeKey': 'INTERNSHIP',
    'primaryCv': {'id': 'cv-1', 'fileName': 'NguyenVanAn_CV_Flutter_2026.pdf'},
    'hasAvatar': false,
    'educations': [
      {
        'id': 'edu-1',
        'school': 'Đại học Công Thương TP.HCM (HUIT)',
        'major': 'Công nghệ Thông tin',
        'startDate': '2023-09-01',
        'endDate': '2027-06-30',
        'current': true,
      }
    ],
    'experiences': [
      {
        'id': 'exp-1',
        'company': 'CLB Lập trình Di động HUIT',
        'position': 'Trưởng nhóm Mobile Flutter',
        'startDate': '2024-10-01',
        'endDate': '2026-10-15',
        'current': true,
      }
    ],
    'skills': [
      {'id': 'sk-1', 'name': 'Flutter'},
      {'id': 'sk-2', 'name': 'Dart'},
      {'id': 'sk-3', 'name': 'TypeScript'},
      {'id': 'sk-4', 'name': 'Git'},
    ],
    'links': [
      {'id': 'lk-1', 'label': 'GitHub', 'url': 'https://github.com/nguyenvanan'},
      {'id': 'lk-2', 'label': 'Portfolio', 'url': 'https://an-portfolio.dev'},
    ],
  };

  @override
  Future<Map<String, dynamic>> catalogs({required String token}) async => {
    'industries': [{'key': 'IT', 'name': 'Công nghệ thông tin'}],
    'educationLevels': [{'key': 'UNIVERSITY', 'name': 'Đại học'}],
    'jobTypes': [{'key': 'INTERNSHIP', 'name': 'Thực tập sinh'}],
  };

  @override
  Future<List<Map<String, dynamic>>> skills({required String token}) async => [
    {'id': 'sk-1', 'name': 'Flutter'},
    {'id': 'sk-2', 'name': 'Dart'},
    {'id': 'sk-3', 'name': 'TypeScript'},
    {'id': 'sk-4', 'name': 'Node.js'},
    {'id': 'sk-5', 'name': 'PostgreSQL'},
  ];
}

class _MockCompanyRepo extends Fake implements CompanyRepository {
  @override
  Future<List<Map<String, dynamic>>> mine({required String token}) async => [
    {
      'id': 'comp-1',
      'name': 'NovaTech Solutions Việt Nam',
      'industry': 'Công nghệ phần mềm & Dịch vụ số',
      'description': 'Doanh nghiệp tiên phong trong các giải pháp chuyển đổi số doanh nghiệp, đào tạo và phát triển nguồn nhân lực công nghệ trẻ.',
      'address': 'Tầng 12, Tòa nhà Innovation, Khu Công nghệ Cao, TP. Thủ Đức, TP.HCM',
      'contactEmail': 'recruitment@novatech.vn',
      'phone': '02838999999',
      'website': 'https://novatech.vn',
      'taxCode': '0312345678',
      'logoFileId': 'logo-1',
      'coverFileId': 'cover-1',
    }
  ];

  @override
  Future<List<Map<String, dynamic>>> moderationNotices({
    required String token,
    required String companyId,
    int page = 1,
  }) async => [
    {
      'id': 'notice-1',
      'createdAt': '2026-10-15T09:00:00.000Z',
      'decision': 'ACCEPTED',
      'reason': 'Hồ sơ doanh nghiệp đã được Admin xác minh tính hợp pháp và kích hoạt trạng thái tuyển dụng chính thức.',
      'moderatorName': 'Ban Quản trị InternGo',
    }
  ];
}

class _MockInterviewRepo extends Fake implements InterviewRepository {
  @override
  Future<ApiListResult> list({required String token}) async => const ApiListResult(
    items: [
      {
        'id': 'int-1',
        'roundNumber': 1,
        'status': 'CONFIRMED',
        'scheduledStart': '2026-10-25T14:00:00.000Z',
        'scheduledEnd': '2026-10-25T15:00:00.000Z',
        'modeKey': 'ONLINE',
        'locationOrLink': 'Google Meet: https://meet.google.com/abc-defg-hij',
        'jobTitle': 'Thực tập sinh Lập trình Flutter',
        'companyName': 'NovaTech Solutions',
        'candidateName': 'Nguyễn Văn An',
      }
    ],
    meta: {'page': 1, 'pageSize': 50, 'total': 1},
  );

  @override
  Future<Map<String, dynamic>> detail({required String token, required String interviewId}) async => {
    'id': 'int-1',
    'roundNumber': 1,
    'status': 'CONFIRMED',
    'scheduledStart': '2026-10-25T14:00:00.000Z',
    'scheduledEnd': '2026-10-25T15:00:00.000Z',
    'modeKey': 'Phỏng vấn Trực tuyến (Online)',
    'locationOrLink': 'Google Meet: https://meet.google.com/abc-defg-hij',
    'jobTitle': 'Thực tập sinh Lập trình Flutter Mobile',
    'companyName': 'NovaTech Solutions Việt Nam',
    'candidateName': 'Nguyễn Văn An',
    'rescheduleCount': 0,
    'maxReschedules': 2,
  };

  @override
  Future<Map<String, dynamic>> evaluation({required String token, required String interviewId}) async => {
    'technicalScore': 5,
    'communicationScore': 4,
    'problemSolvingScore': 4,
    'attitudeScore': 5,
    'fitScore': 4,
    'averageScore': 4.4,
    'conclusion': 'RECOMMEND_HIRE',
    'notes': 'Ứng viên nắm rất vững kiến trúc Flutter, tư duy giải thuật tốt, thái độ cầu tiến và hòa đồng.',
  };

  @override
  Future<List<Map<String, dynamic>>> internalNotes({required String token, required String interviewId}) async => [
    {
      'id': 'note-1',
      'authorName': 'Lead Recruiter',
      'createdAt': '2026-10-16T10:00:00.000Z',
      'text': 'Đã xem CV và bài test kỹ thuật. Hồ sơ rất tiềm năng cho dự án trọng điểm.',
    }
  ];
}

class _MockReportsRepo extends Fake implements ReportsRepository {
  @override
  Future<List<ReportModel>> mine({required String token, int page = 1}) async => [
    ReportModel(
      id: 'rep-1',
      jobId: 'job-99',
      reporterUserId: 'user-123',
      reasonCode: 'MISLEADING_INFO',
      description: 'Tin tuyển dụng thông báo phụ cấp 5 triệu nhưng khi liên hệ thực tế báo không lương.',
      status: 'REVIEWING',
      submittedAt: DateTime(2026, 10, 14, 15, 30),
      evidence: const [],
    )
  ];

  @override
  Future<List<ReportModel>> adminQueue({required String token, int page = 1, String? status}) async => [
    ReportModel(
      id: 'rep-1',
      jobId: 'job-99',
      reporterUserId: 'candidate-456',
      reasonCode: 'FAKE_JOB',
      description: 'Dấu hiệu thu phí ứng viên khi phỏng vấn trái quy định pháp luật.',
      status: 'SUBMITTED',
      submittedAt: DateTime(2026, 10, 16, 8, 45),
      evidence: const [
        {'id': 'ev-1', 'mediaType': 'image/png', 'sizeBytes': 245000}
      ],
      caseConversationId: 'conv-99',
    )
  ];

  @override
  Future<ReportModel> adminDetail({required String token, required String reportId}) async => ReportModel(
    id: 'rep-1',
    jobId: 'job-99',
    reporterUserId: 'candidate-456',
    reasonCode: 'FAKE_JOB',
    description: 'Dấu hiệu thu phí đặt cọc khi phỏng vấn thực tập sinh trái với chính sách bảo vệ người học việc của InternGo.',
    status: 'REVIEWING',
    submittedAt: DateTime(2026, 10, 16, 8, 45),
    evidence: const [
      {'id': 'ev-1', 'mediaType': 'image/png', 'sizeBytes': 245000}
    ],
    caseConversationId: 'conv-99',
  );

  @override
  Future<Map<String, dynamic>> caseConversation({
    required String token,
    required String caseId,
    required String conversationId,
    required String supportReason,
  }) async => {
    'messages': [
      {
        'id': 'm-1',
        'senderUserId': 'recruiter-88',
        'text': 'Chào bạn, bạn cần đóng 500.000đ lệ phí giữ chỗ trước buổi phỏng vấn.',
        'createdAt': '2026-10-15T14:20:00.000Z',
      },
      {
        'id': 'm-2',
        'senderUserId': 'candidate-456',
        'text': 'Theo quy định của InternGo và Luật lao động, việc thu phí phỏng vấn là vi phạm quy định.',
        'createdAt': '2026-10-15T14:22:00.000Z',
      },
    ]
  };
}

class _MockChatRepo extends Fake implements ChatRepository {
  @override
  Future<List<ConversationModel>> conversations({required String token, int page = 1}) async => [
    ConversationModel(
      id: 'conv-1',
      candidateUserId: 'user-123',
      jobId: 'job-1',
      applicationId: 'app-1',
      createdAt: DateTime(2026, 10, 16, 14, 0),
      jobTitle: 'Thực tập sinh Lập trình Flutter',
      companyName: 'NovaTech Solutions',
      candidateName: 'Nguyễn Văn An',
      isReadOnly: false,
      unreadCount: 1,
    ),
    ConversationModel(
      id: 'conv-2',
      candidateUserId: 'user-123',
      jobId: 'job-2',
      applicationId: 'app-2',
      createdAt: DateTime(2026, 10, 15, 10, 0),
      jobTitle: 'Fresher Backend Node.js',
      companyName: 'VNG Corporation',
      candidateName: 'Nguyễn Văn An',
      isReadOnly: false,
      unreadCount: 0,
    ),
  ];

  @override
  Future<ConversationModel> conversationById({
    required String token,
    required String conversationId,
  }) async => ConversationModel(
    id: 'conv-1',
    candidateUserId: 'user-123',
    jobId: 'job-1',
    applicationId: 'app-1',
    createdAt: DateTime(2026, 10, 16, 14, 0),
    jobTitle: 'Thực tập sinh Lập trình Flutter',
    companyName: 'NovaTech Solutions',
    candidateName: 'Nguyễn Văn An',
    isReadOnly: false,
    unreadCount: 0,
  );

  @override
  Future<ChatMessagePage> messages({
    required String token,
    required String conversationId,
    String? cursor,
  }) async => ChatMessagePage(
    messages: [
      ChatMessageModel(
        id: 'msg-1',
        conversationId: 'conv-1',
        senderUserId: 'user-123',
        text: 'Em chào chị Mai, em đã gửi đơn ứng tuyển vị trí Thực tập sinh Flutter ạ.',
        createdAt: DateTime(2026, 10, 16, 14, 0),
      ),
      ChatMessageModel(
        id: 'msg-2',
        conversationId: 'conv-1',
        senderUserId: 'recruiter-1',
        text: 'Chào em An, chị đã xem hồ sơ của em. Dự án tốt nghiệp của em rất phù hợp với định hướng của team!',
        createdAt: DateTime(2026, 10, 16, 14, 15),
      ),
      ChatMessageModel(
        id: 'msg-3',
        conversationId: 'conv-1',
        senderUserId: 'recruiter-1',
        text: 'Chị vừa gửi lịch phỏng vấn chuyên môn vào chiều ngày 25/10 trên ứng dụng, em kiểm tra và xác nhận giúp chị nhé.',
        createdAt: DateTime(2026, 10, 16, 14, 20),
      ),
      ChatMessageModel(
        id: 'msg-4',
        conversationId: 'conv-1',
        senderUserId: 'user-123',
        text: 'Dạ vâng, em đã nhận được thông báo và xác nhận lịch hẹn rồi ạ. Em cảm ơn chị!',
        createdAt: DateTime(2026, 10, 16, 14, 25),
      ),
    ],
    nextCursor: null,
  );
}

class _MockNotificationsRepo extends Fake implements NotificationsRepository {
  @override
  Future<List<NotificationModel>> notifications({required String token, int page = 1}) async => [
    NotificationModel(
      id: 'notif-1',
      category: 'INTERVIEW',
      eventKey: 'INTERVIEW_SCHEDULED',
      title: 'Lịch phỏng vấn mới',
      body: 'NovaTech Solutions đã lên lịch phỏng vấn chuyên môn vào lúc 14:00 ngày 25/10.',
      resourceType: 'INTERVIEW',
      resourceId: 'int-1',
      createdAt: DateTime(2026, 10, 16, 14, 20),
      isRead: false,
    ),
    NotificationModel(
      id: 'notif-2',
      category: 'APPLICATION',
      eventKey: 'APPLICATION_REVIEWING',
      title: 'Đơn ứng tuyển đang xét duyệt',
      body: 'Hồ sơ Thực tập sinh Flutter của bạn đã được nhà tuyển dụng mở xem chi tiết.',
      resourceType: 'APPLICATION',
      resourceId: 'app-1',
      createdAt: DateTime(2026, 10, 15, 14, 30),
      isRead: true,
    ),
    NotificationModel(
      id: 'notif-3',
      category: 'CHAT',
      eventKey: 'NEW_MESSAGE',
      title: 'Tin nhắn mới từ Chị Mai (HR)',
      body: 'Em kiểm tra lịch phỏng vấn và xác nhận nhé!',
      resourceType: 'CONVERSATION',
      resourceId: 'conv-1',
      createdAt: DateTime(2026, 10, 16, 14, 21),
      isRead: true,
    ),
  ];

  @override
  Future<List<NotificationPreferenceModel>> preferences({required String token}) async => [
    const NotificationPreferenceModel(category: 'APPLICATION', pushEnabled: true),
    const NotificationPreferenceModel(category: 'INTERVIEW', pushEnabled: true),
    const NotificationPreferenceModel(category: 'CHAT', pushEnabled: true),
    const NotificationPreferenceModel(category: 'SYSTEM', pushEnabled: false),
  ];

  @override
  Future<void> registerDeviceToken({required String token, required String fcmToken}) async {}
}

class _MockAdminRepo extends AdminRepository {
  _MockAdminRepo() : super(ApiClient(baseUrl: ''));

  @override
  Future<ApiListResult> searchCompanies({
    required String token,
    String query = '',
    String? verificationStatus,
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'company-1',
        'name': 'NovaTech Solutions Việt Nam',
        'industryKey': 'TECHNOLOGY',
        'address': 'TP. Thủ Đức, TP.HCM',
        'jobCount': 4,
        'currentRecruiter': {
          'id': 'recruiter-1',
          'displayName': 'Lê Hoàng Nam (HR Lead)',
          'email': 'nam.le@novatech.vn',
          'status': 'ACTIVE',
        },
      },
      {
        'id': 'company-2',
        'name': 'FPT Software Academy',
        'industryKey': 'EDUCATION_IT',
        'address': 'Quận 9, TP.HCM',
        'jobCount': 8,
        'currentRecruiter': {
          'id': 'recruiter-2',
          'displayName': 'Phạm Thu Trang',
          'email': 'trang.pham@fpt.com',
          'status': 'ACTIVE',
        },
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 2},
  );

  @override
  Future<ApiListResult> searchRecruiters({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'recruiter-3',
        'displayName': 'Nguyễn Minh Quân (Senior HR)',
        'email': 'quan.nguyen@novatech.vn',
        'status': 'ACTIVE',
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 1},
  );

  @override
  Future<ApiListResult> searchAdmins({
    required String token,
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async => const ApiListResult(
    items: [
      {
        'id': 'admin-1',
        'displayName': 'Trần Quốc Bảo (Super Admin)',
        'email': 'bao.admin@interngo.vn',
        'status': 'ACTIVE',
        'canCreateAdmin': true,
      },
      {
        'id': 'admin-2',
        'displayName': 'Hoàng Văn Đức (Moderator)',
        'email': 'duc.moderator@interngo.vn',
        'status': 'ACTIVE',
        'canCreateAdmin': false,
      },
    ],
    meta: {'page': 1, 'pageSize': 20, 'total': 2},
  );
}

class _MockApiAdapter implements HttpClientAdapter {
  ResponseBody _json(Object value, {int statusCode = HttpStatus.ok}) =>
      ResponseBody.fromString(
        jsonEncode(value),
        statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.contains('/applications')) {
      if (path.endsWith('/snapshot')) {
        return _json({
          'success': true,
          'data': {
            'id': 'snapshot-1',
            'applicationId': 'app-1',
            'source': 'ELECTRONIC_PROFILE',
            'profile': {
              'profile': {
                'fullName': 'Nguyễn Văn An',
                'email': 'sinhvien.an@interngo.vn',
                'phone': '0912345678',
                'educations': [
                  {
                    'school': 'Đại học Công Thương TP.HCM (HUIT)',
                    'major': 'Công nghệ Thông tin',
                  }
                ],
                'experiences': [
                  {
                    'company': 'CLB Lập trình Di động HUIT',
                    'position': 'Trưởng nhóm Mobile Flutter',
                  }
                ],
                'skills': ['Flutter', 'Dart', 'Git', 'REST API'],
              },
            },
            'document': {'id': 'doc-1'},
          },
        });
      }
      if (RegExp(r'/applications/[^/]+$').hasMatch(path)) {
        return _json({
          'success': true,
          'data': {
            'id': 'app-1',
            'candidateUserId': 'user-123',
            'jobId': 'job-1',
            'jobTitle': 'Thực tập sinh Lập trình Flutter',
            'companyName': 'NovaTech Solutions',
            'status': 'REVIEWING',
            'submittedAt': '2026-10-15T10:00:00.000Z',
            'statusHistory': [
              {'fromStatus': null, 'toStatus': 'SUBMITTED', 'occurredAt': '2026-10-15T10:00:00.000Z'},
              {'fromStatus': 'SUBMITTED', 'toStatus': 'REVIEWING', 'occurredAt': '2026-10-15T14:30:00.000Z'},
            ],
            'candidate': {
              'fullName': 'Nguyễn Văn An',
              'email': 'sinhvien.an@interngo.vn',
              'phone': '0912345678',
            },
          },
        });
      }
      return _json({
        'success': true,
        'data': [
          {
            'id': 'app-1',
            'candidateUserId': 'user-123',
            'jobId': 'job-1',
            'jobTitle': 'Thực tập sinh Lập trình Flutter',
            'companyName': 'NovaTech Solutions',
            'status': 'REVIEWING',
            'submittedAt': '2026-10-15T10:00:00.000Z',
            'statusHistory': [
              {'fromStatus': null, 'toStatus': 'SUBMITTED', 'occurredAt': '2026-10-15T10:00:00.000Z'},
              {'fromStatus': 'SUBMITTED', 'toStatus': 'REVIEWING', 'occurredAt': '2026-10-15T14:30:00.000Z'},
            ],
          }
        ],
        'meta': {'page': 1, 'pageSize': 50, 'total': 1},
      });
    }

    if (path.contains('/admin/audit-logs')) {
      return _json({
        'success': true,
        'data': [
          {
            'id': 'audit-1',
            'action': 'TRANSFER_COMPANY',
            'actorUserId': 'admin-1',
            'targetType': 'COMPANY',
            'targetId': 'company-1',
            'reason': 'Chuyển giao quyền sở hữu công ty theo đề nghị văn bản của đại diện pháp luật doanh nghiệp.',
            'createdAt': '2026-10-16T15:00:00.000Z',
          },
          {
            'id': 'audit-2',
            'action': 'HIDE_JOB',
            'actorUserId': 'admin-1',
            'targetType': 'JOB',
            'targetId': 'job-99',
            'reason': 'Phát hiện nội dung có dấu hiệu thu phí người học việc, tạm ẩn để xác minh.',
            'createdAt': '2026-10-16T09:30:00.000Z',
          },
        ],
        'meta': {'page': 1, 'pageSize': 50, 'total': 2},
      });
    }

    return _json({'success': true, 'data': {}});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadCustomFonts();

    const channel = MethodChannel('plugins.flutter.io/firebase_core');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'Firebase#initializeCore') {
        return [
          {
            'name': '[DEFAULT]',
            'options': {
              'apiKey': 'fake',
              'appId': 'fake',
              'messagingSenderId': 'fake',
              'projectId': 'fake',
            },
            'pluginConstants': {},
          }
        ];
      }
      return null;
    });

    const msgChannel = MethodChannel('plugins.flutter.io/firebase_messaging');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(msgChannel, (call) async => null);
  });

  final api = ApiClient(
    baseUrl: 'https://api.interngo.vn/api',
    dio: Dio(BaseOptions(baseUrl: 'https://api.interngo.vn/api/'))
      ..httpClientAdapter = _MockApiAdapter(),
  );

  final candidateSession = AccountSession(
    id: 'cand-1',
    email: 'sinhvien.an@interngo.vn',
    displayName: 'Nguyễn Văn An',
    role: UserRole.candidate,
    status: AccountStatus.active,
    permissions: const {},
  );

  final recruiterSession = AccountSession(
    id: 'rec-1',
    email: 'recruiter.mai@novatech.vn',
    displayName: 'Chị Mai (HR Lead)',
    role: UserRole.recruiter,
    status: AccountStatus.active,
    permissions: const {},
  );

  final adminSession = AccountSession(
    id: 'adm-1',
    email: 'admin.bao@interngo.vn',
    displayName: 'Trần Quốc Bảo (Super Admin)',
    role: UserRole.admin,
    status: AccountStatus.active,
    permissions: const {'CAN_CREATE_ADMIN'},
  );

  final screens = <String, (Widget, AccountSession?)>{
    '01_dang_nhap.png': (const SignInScreen(), null),
    '02_dang_ky.png': (const SignUpScreen(), null),
    '03_quen_mat_khau.png': (const PasswordResetScreen(), null),
    '04_loi_xac_thuc.png': (const AuthErrorScreen(), null),
    '05_ung_vien_kham_pha_viec_lam.png': (const CandidateJobsScreen(), candidateSession),
    '06_ung_vien_viec_lam_da_luu.png': (const CandidateJobsScreen(showSavedOnly: true), candidateSession),
    '07_ung_vien_chi_tiet_viec_lam.png': (const CandidateJobDetailScreen(jobId: 'job-1'), candidateSession),
    '08_ung_vien_nop_don.png': (const ApplyToJobScreen(jobId: 'job-1'), candidateSession),
    '09_ung_vien_ho_so_ca_nhan.png': (const CandidateProfileScreen(), candidateSession),
    '10_ung_vien_danh_sach_don.png': (const ApplicationsScreen(role: UserRole.candidate), candidateSession),
    '11_ung_vien_chi_tiet_don.png': (const ApplicationDetailScreen(applicationId: 'app-1', role: UserRole.candidate), candidateSession),
    '12_ung_vien_danh_sach_phong_van.png': (const InterviewsScreen(role: UserRole.candidate), candidateSession),
    '13_ung_vien_chi_tiet_phong_van.png': (const InterviewDetailScreen(interviewId: 'int-1', role: UserRole.candidate), candidateSession),
    '14_ung_vien_gui_bao_cao.png': (const SubmitReportScreen(jobId: 'job-1'), candidateSession),
    '15_ung_vien_danh_sach_bao_cao.png': (const MyReportsScreen(), candidateSession),
    '16_danh_sach_cuoc_tro_chuyen.png': (const ConversationListScreen(), candidateSession),
    '17_phong_chat_1_1.png': (const ChatThreadScreen(conversationId: 'conv-1'), candidateSession),
    '18_trung_tam_thong_bao.png': (const NotificationsScreen(), candidateSession),
    '19_nha_tuyen_dung_trang_chu.png': (const RoleHomeScreen(role: UserRole.recruiter), recruiterSession),
    '20_nha_tuyen_dung_quan_ly_cong_ty.png': (const CompanyManagementScreen(), recruiterSession),
    '21_nha_tuyen_dung_thong_bao_kiem_duyet.png': (const CompanyModerationNoticesScreen(companyId: 'comp-1'), recruiterSession),
    '22_nha_tuyen_dung_danh_sach_tin.png': (const RecruiterJobsScreen(), recruiterSession),
    '23_nha_tuyen_dung_dang_tin_moi.png': (const RecruiterJobEditorScreen(companyId: 'comp-1'), recruiterSession),
    '24_nha_tuyen_dung_danh_sach_ung_vien.png': (const ApplicationsScreen(role: UserRole.recruiter), recruiterSession),
    '25_nha_tuyen_dung_chi_tiet_don.png': (const ApplicationDetailScreen(applicationId: 'app-1', role: UserRole.recruiter), recruiterSession),
    '26_nha_tuyen_dung_dat_lich_phong_van.png': (const ScheduleInterviewScreen(applicationId: 'app-1'), recruiterSession),
    '27_nha_tuyen_dung_danh_sach_phong_van.png': (const InterviewsScreen(role: UserRole.recruiter), recruiterSession),
    '28_nha_tuyen_dung_chi_tiet_phong_van.png': (const InterviewDetailScreen(interviewId: 'int-1', role: UserRole.recruiter), recruiterSession),
    '29_admin_trang_chu.png': (const RoleHomeScreen(role: UserRole.admin), adminSession),
    '30_admin_danh_sach_bao_cao.png': (const AdminReportsScreen(), adminSession),
    '31_admin_chi_tiet_bao_cao.png': (const AdminReportDetailScreen(reportId: 'rep-1'), adminSession),
    '32_admin_xem_chat_bao_cao.png': (const AdminCaseConversationScreen(caseId: 'rep-1', conversationId: 'conv-99', supportReason: 'Xác minh khiếu nại thu phí trái quy định'), adminSession),
    '33_admin_nhat_ky_kiem_toan.png': (const AdminAuditScreen(), adminSession),
    '34_admin_chuyen_giao_cong_ty.png': (const AdminCompanyTransferScreen(), adminSession),
    '35_admin_phan_quyen_he_thong.png': (const AdminCapabilitiesScreen(), adminSession),
    '36_chan_doan_ket_noi.png': (const DevelopmentDiagnosticScreen(), adminSession),
  };

  for (final entry in screens.entries) {
    testWidgets('Capture ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = GlobalKey();
      final widget = entry.value.$1;
      final session = entry.value.$2;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            jobsRepositoryProvider.overrideWithValue(_MockJobsRepo()),
            profileRepositoryProvider.overrideWithValue(_MockProfileRepo()),
            companyRepositoryProvider.overrideWithValue(_MockCompanyRepo()),
            interviewRepositoryProvider.overrideWithValue(_MockInterviewRepo()),
            reportsRepositoryProvider.overrideWithValue(_MockReportsRepo()),
            chatRepositoryProvider.overrideWithValue(_MockChatRepo()),
            notificationsRepositoryProvider.overrideWithValue(_MockNotificationsRepo()),
            adminRepositoryProvider.overrideWithValue(_MockAdminRepo()),
            authGatewayProvider.overrideWithValue(_MockAuthGateway()),
            firebaseUserProvider.overrideWithValue(AsyncData<firebase.User?>(_FakeFirebaseUser())),
            firebaseIdTokenProvider.overrideWith((ref) async => 'fake-token'),
            firebaseClientConfiguredProvider.overrideWithValue(true),
            if (session != null)
              authSessionProvider.overrideWith((ref) async => session),
          ],
          child: MaterialApp(
            theme: InternGoTheme.light,
            home: RepaintBoundary(key: key, child: widget),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await _capture(tester, key, entry.key);
    });
  }
}

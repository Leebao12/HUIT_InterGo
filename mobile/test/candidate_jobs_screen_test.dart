import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/config/build_environment.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/jobs/candidate_browse_components.dart';
import 'package:interngo_mobile/features/jobs/candidate_jobs_screen.dart';
import 'package:interngo_mobile/features/jobs/job_models.dart';
import 'package:interngo_mobile/features/jobs/jobs_providers.dart';
import 'package:interngo_mobile/features/jobs/jobs_repository.dart';

class _FakeJobsRepository extends Fake implements JobsRepository {
  final _alerts = <Map<String, dynamic>>[];
  bool failNextAlert = false;

  @override
  Future<List<Map<String, dynamic>>> jobAlerts({required String token}) async =>
      [..._alerts];

  @override
  Future<Map<String, dynamic>> createJobAlert({
    required String token,
    String? keyword,
    String? industryKey,
    String? location,
    String? workModeKey,
    String? jobTypeKey,
    int? salaryMin,
  }) async {
    if (failNextAlert) {
      failNextAlert = false;
      throw StateError('Save failed');
    }
    final alert = <String, dynamic>{'id': 'alert-1', 'keyword': keyword};
    _alerts.add(alert);
    return alert;
  }

  @override
  Future<Map<String, dynamic>> publicBrowseCatalogs() async => {
    'industries': <Map<String, dynamic>>[],
    'workModes': <Map<String, dynamic>>[],
    'jobTypes': <Map<String, dynamic>>[],
  };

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
  }) async => const JobPageModel(items: [], page: 1, pageSize: 20, total: 0);
}

class _FakeFirebaseUser extends Fake implements firebase.User {
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'test-token';
}

void main() {
  testWidgets('places the job count below the title on a narrow screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 375,
            child: BrowseResultsHeading(
              title: 'Việc làm dành cho bạn',
              resultCount: 6,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.filter_list),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.notifications_outlined),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final title = tester.getRect(find.text('Việc làm dành cho bạn'));
    final count = tester.getRect(find.text('6 việc làm'));
    expect(count.top, greaterThan(title.bottom));
    expect(count.left, title.left);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows save failure and confirmation inside the job alert sheet',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _FakeJobsRepository()..failNextAlert = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            jobsRepositoryProvider.overrideWithValue(repository),
            firebaseUserProvider.overrideWith(
              (ref) => Stream<firebase.User?>.value(_FakeFirebaseUser()),
            ),
            authSessionProvider.overrideWith(
              (ref) async => const AccountSession(
                id: 'candidate-1',
                email: 'candidate@example.test',
                displayName: 'Candidate',
                role: UserRole.candidate,
                status: AccountStatus.active,
                permissions: {},
              ),
            ),
          ],
          child: const MaterialApp(home: CandidateJobsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final alerts = find.byTooltip('Thông báo việc làm');
      await tester.ensureVisible(alerts);
      await tester.tap(alerts);
      await tester.pumpAndSettle();

      final save = find.text('Lưu thông báo');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Không thể lưu thông báo việc làm'),
        findsOneWidget,
      );

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Đã lưu thông báo việc làm.'), findsOneWidget);
      expect(find.text('Chưa có thông báo nào được lưu.'), findsNothing);
      expect(find.text('Thông báo việc làm mới'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Đã lưu'))
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('keeps the Candidate discovery title readable at 390dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobsRepositoryProvider.overrideWithValue(_FakeJobsRepository()),
          firebaseUserProvider.overrideWith(
            (ref) => Stream<firebase.User?>.value(null),
          ),
        ],
        child: const MaterialApp(home: CandidateJobsScreen()),
      ),
    );
    await tester.pump();

    final title = find.text('InternGo');
    expect(title, findsOneWidget);
    expect(find.text('Chọn lĩnh vực'), findsOneWidget);
    expect(find.text('Việc làm dành cho bạn'), findsOneWidget);
  });

  testWidgets('keeps browsing public and offers optional guest sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobsRepositoryProvider.overrideWithValue(_FakeJobsRepository()),
          firebaseClientConfiguredProvider.overrideWithValue(true),
          firebaseUserProvider.overrideWith(
            (ref) => Stream<firebase.User?>.value(null),
          ),
        ],
        child: const MaterialApp(home: CandidateJobsScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Gợi ý'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });
}

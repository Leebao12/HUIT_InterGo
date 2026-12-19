import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';
import 'package:interngo_mobile/features/interviews/interview_providers.dart';
import 'package:interngo_mobile/features/interviews/interview_repository.dart';
import 'package:interngo_mobile/features/interviews/interview_screens.dart';

class _FakeInterviewRepository extends Fake implements InterviewRepository {
  final confirmationCompleter = Completer<void>();
  var confirmationCalls = 0;
  var status = 'PENDING_CONFIRMATION';

  @override
  Future<Map<String, dynamic>> detail({
    required String token,
    required String interviewId,
  }) async => {
    'id': interviewId,
    'roundNumber': 1,
    'status': status,
    'scheduledStart': '2030-01-01T09:00:00.000Z',
    'scheduledEnd': '2030-01-01T09:30:00.000Z',
    'history': <Map<String, dynamic>>[],
  };

  @override
  Future<Map<String, dynamic>> confirm({
    required String token,
    required String interviewId,
  }) async {
    confirmationCalls += 1;
    await confirmationCompleter.future;
    status = 'CONFIRMED';
    return {'status': status};
  }
}

class _FakeFirebaseUser extends Fake implements firebase.User {
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'test-token';
}

void main() {
  testWidgets('prevents duplicate interview confirmation while waiting', (
    tester,
  ) async {
    final repository = _FakeInterviewRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          interviewRepositoryProvider.overrideWithValue(repository),
          firebaseUserProvider.overrideWithValue(
            AsyncData<firebase.User?>(_FakeFirebaseUser()),
          ),
        ],
        child: const MaterialApp(
          home: InterviewDetailScreen(
            interviewId: 'test-interview',
            role: UserRole.candidate,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Xác nhận tham gia'), findsOneWidget);

    await tester.tap(find.text('Xác nhận tham gia'));
    await tester.pump();
    await tester.pump();

    expect(repository.confirmationCalls, 1);
    expect(find.text('Đang xác nhận...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    repository.confirmationCompleter.complete();
    await tester.pumpAndSettle();

    expect(repository.status, 'CONFIRMED');
    expect(repository.confirmationCalls, 1);
  });

  testWidgets('OTHER interview reason enables confirmation after detail', (
    tester,
  ) async {
    (String, String?)? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                result = await showInterviewReasonDialog(
                  context,
                  title: 'Hủy phỏng vấn',
                  codes: const {
                    'SCHEDULE_CONFLICT': 'Trùng lịch',
                    'PERSONAL_REASON': 'Lý do cá nhân',
                    'TECHNICAL_ISSUE': 'Sự cố kỹ thuật',
                    'OTHER': 'Lý do khác',
                  },
                  detailForOther: true,
                );
              },
              child: const Text('Mở hộp thoại'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở hộp thoại'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Lý do khác').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'Slot already started');
    await tester.pump(const Duration(milliseconds: 100));

    final confirm = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xác nhận'),
    );
    expect(confirm.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(result, ('OTHER', 'Slot already started'));
  });
}

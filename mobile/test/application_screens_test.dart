import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/applications/application_screens.dart';
import 'package:interngo_mobile/features/auth/auth_models.dart';
import 'package:interngo_mobile/features/auth/auth_providers.dart';

class _ApplicationAdapter implements HttpClientAdapter {
  var status = 'SUBMITTED';
  var applicationListRequests = 0;
  Map<String, Object?>? processedBody;

  Map<String, Object?> _application() => {
    'id': 'application-1',
    'candidateUserId': 'candidate-1',
    'jobId': 'job-1',
    'jobTitle': 'UI/UX Designer Intern',
    'companyName': 'NovaTech Solutions',
    'status': status,
    'submittedAt': '2026-10-09T10:00:00.000Z',
    'reasonCode': null,
    'reasonDetail': null,
    'statusHistory': [
      {
        'fromStatus': null,
        'toStatus': 'SUBMITTED',
        'occurredAt': '2026-10-09T10:00:00.000Z',
      },
      if (status != 'SUBMITTED')
        {
          'fromStatus': 'SUBMITTED',
          'toStatus': 'REVIEWING',
          'occurredAt': '2026-10-09T10:01:00.000Z',
        },
      if (status == 'REJECTED')
        {
          'fromStatus': 'REVIEWING',
          'toStatus': 'REJECTED',
          'occurredAt': '2026-10-09T10:02:00.000Z',
          'reasonCode': processedBody?['reasonCode'],
          'reasonDetail': processedBody?['reasonDetail'],
        },
    ],
  };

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
    if (options.method == 'GET' && options.uri.path == '/api/v1/applications') {
      applicationListRequests++;
      return _json({
        'success': true,
        'data': [_application()],
        'meta': {'page': 1, 'pageSize': 50, 'total': 1},
        'requestId': 'list-request',
      });
    }

    if (options.method == 'POST' &&
        options.uri.path == '/api/v1/applications/application-1/open') {
      if (status == 'SUBMITTED') status = 'REVIEWING';
      return _json({
        'success': true,
        'data': _application(),
        'requestId': 'open-request',
      });
    }

    if (options.method == 'PATCH' &&
        options.uri.path == '/api/v1/applications/application-1') {
      processedBody = Map<String, Object?>.from(options.data as Map);
      status = processedBody!['status']! as String;
      return _json({
        'success': true,
        'data': _application(),
        'requestId': 'process-request',
      });
    }

    if (options.method == 'GET' &&
        options.uri.path == '/api/v1/applications/application-1/snapshot') {
      return _json({
        'success': true,
        'data': {
          'id': 'snapshot-1',
          'applicationId': 'application-1',
          'source': 'ELECTRONIC_PROFILE',
          'profile': {
            'profile': {
              'fullName': 'Acceptance Candidate',
              'email': 'candidate@example.dev',
              'educations': <Object?>[],
              'experiences': <Object?>[],
              'skills': <String>[],
            },
          },
          'document': {'id': null},
        },
        'requestId': 'snapshot-request',
      });
    }

    if (options.method == 'GET' && options.uri.path == '/api/v1/jobs/job-1') {
      return _json({
        'success': false,
        'error': {'code': 'RESOURCE_NOT_FOUND'},
        'requestId': 'job-request',
      }, statusCode: HttpStatus.notFound);
    }

    return _json({
      'success': false,
      'error': {'code': 'INTERNAL_ERROR'},
      'requestId': 'unexpected-request',
    }, statusCode: HttpStatus.internalServerError);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets(
    'refreshes Recruiter Applications after returning from opened detail',
    (tester) async {
      final adapter = _ApplicationAdapter();
      final api = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      final router = GoRouter(
        initialLocation: '/recruiter/applications',
        routes: [
          GoRoute(
            path: '/recruiter/applications',
            builder: (context, state) =>
                const ApplicationsScreen(role: UserRole.recruiter),
          ),
          GoRoute(
            path: '/recruiter/applications/:applicationId',
            builder: (context, state) => ApplicationDetailScreen(
              applicationId: state.pathParameters['applicationId']!,
              role: UserRole.recruiter,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            firebaseIdTokenProvider.overrideWith(
              (ref) async => 'firebase-token',
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(adapter.applicationListRequests, 1);
      expect(find.textContaining('Đã gửi'), findsOneWidget);

      await tester.tap(find.text('UI/UX Designer Intern'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.textContaining('Đang xét duyệt'), findsWidgets);
      expect(adapter.status, 'REVIEWING');

      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.textContaining('Đang xét duyệt'), findsOneWidget);
      expect(adapter.applicationListRequests, 2);
    },
  );

  testWidgets(
    'processes a recruiter rejection with OTHER detail and closes its dialog',
    (tester) async {
      final adapter = _ApplicationAdapter();
      final api = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      final router = GoRouter(
        initialLocation: '/recruiter/applications/application-1',
        routes: [
          GoRoute(
            path: '/recruiter/applications/:applicationId',
            builder: (context, state) => ApplicationDetailScreen(
              applicationId: state.pathParameters['applicationId']!,
              role: UserRole.recruiter,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            firebaseIdTokenProvider.overrideWith(
              (ref) async => 'firebase-token',
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.text('Từ chối ứng viên'), findsOneWidget);
      await tester.tap(find.text('Từ chối ứng viên'));
      await tester.pumpAndSettle();
      expect(find.text('Lý do từ chối'), findsOneWidget);

      await tester.tap(find.text('Chưa phù hợp với yêu cầu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lý do khác'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Xác nhận'));
      await tester.pump();
      expect(find.text('Lý do từ chối'), findsOneWidget);
      expect(adapter.processedBody, isNull);

      await tester.enterText(
        find.byType(TextField),
        'Synthetic recruiter rejection reason',
      );
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(adapter.processedBody?['status'], 'REJECTED');
      expect(adapter.processedBody?['reasonCode'], 'OTHER');
      expect(
        adapter.processedBody?['reasonDetail'],
        'Synthetic recruiter rejection reason',
      );
      expect(find.text('Không được chọn'), findsOneWidget);
    },
  );
}

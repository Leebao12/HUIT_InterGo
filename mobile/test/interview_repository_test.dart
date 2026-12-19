import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/interviews/interview_repository.dart';

class _InterviewAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {'id': 'interview-1'},
        'requestId': 'request-1',
      }),
      HttpStatus.created,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('does not send a schedule whose start has already passed', () async {
    final adapter = _InterviewAdapter();
    final api = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );
    final repository = InterviewRepository(api);

    expect(
      () => repository.schedule(
        token: 'firebase-token',
        applicationId: 'application-1',
        start: DateTime(2020, 1, 1, 9),
        end: DateTime(2020, 1, 1, 10),
      ),
      throwsA(
        isA<ApiFailure>()
            .having((error) => error.code, 'code', 'INTERVIEW_STATE_INVALID')
            .having((error) => error.statusCode, 'statusCode', 409),
      ),
    );

    expect(adapter.request, isNull);
  });

  test(
    'does not send a reschedule proposal whose start has already passed',
    () async {
      final adapter = _InterviewAdapter();
      final api = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      expect(
        () => InterviewRepository(api).requestReschedule(
          token: 'firebase-token',
          interviewId: 'interview-1',
          start: DateTime(2020, 1, 1, 9),
          end: DateTime(2020, 1, 1, 10),
          reasonCode: 'PERSONAL_REASON',
        ),
        throwsA(
          isA<ApiFailure>()
              .having((error) => error.code, 'code', 'INTERVIEW_STATE_INVALID')
              .having((error) => error.statusCode, 'statusCode', 409),
        ),
      );

      expect(adapter.request, isNull);
    },
  );

  test(
    'does not send a proactive schedule change whose start has passed',
    () async {
      final adapter = _InterviewAdapter();
      final api = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      expect(
        () => InterviewRepository(api).changeSchedule(
          token: 'firebase-token',
          interviewId: 'interview-1',
          start: DateTime(2020, 1, 1, 9),
          end: DateTime(2020, 1, 1, 10),
        ),
        throwsA(
          isA<ApiFailure>()
              .having((error) => error.code, 'code', 'INTERVIEW_STATE_INVALID')
              .having((error) => error.statusCode, 'statusCode', 409),
        ),
      );

      expect(adapter.request, isNull);
    },
  );
}

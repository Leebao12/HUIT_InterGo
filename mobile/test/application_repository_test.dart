import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/applications/application_repository.dart';

class _ApplyAdapter implements HttpClientAdapter {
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
        'data': {'id': 'application-1'},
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
  test(
    'Apply sends the selected snapshot source with the idempotency key',
    () async {
      final adapter = _ApplyAdapter();
      final client = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      final result = await ApplicationRepository(client).create(
        token: 'firebase-token',
        jobId: 'job-1',
        idempotencyKey: 'candidate-apply-key-001',
        documentSource: 'ELECTRONIC_PROFILE',
        shareConsentAccepted: true,
      );

      expect(result['id'], 'application-1');
      expect(adapter.request?.method, 'POST');
      expect(adapter.request?.uri.path, '/api/v1/jobs/job-1/applications');
      expect(
        adapter.request?.headers['Idempotency-Key'],
        'candidate-apply-key-001',
      );
      expect(
        adapter.request?.headers['Authorization'],
        'Bearer firebase-token',
      );
    },
  );
}

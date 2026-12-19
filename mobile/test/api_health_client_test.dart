import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_health_client.dart';

class _HealthAdapter implements HttpClientAdapter {
  Uri? requestedUri;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedUri = options.uri;
    return ResponseBody.fromString(
      jsonEncode({'status': 'ok'}),
      HttpStatus.ok,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('calls the configured /api/health endpoint', () async {
    final adapter = _HealthAdapter();
    final client = ApiHealthClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final result = await client.check();

    expect(result.isHealthy, isTrue);
    expect(adapter.requestedUri?.path, '/api/health');
  });

  test('does not call an API when the base URL is absent', () async {
    final client = ApiHealthClient(baseUrl: '');

    final result = await client.check();

    expect(result.isHealthy, isFalse);
    expect(result.message, 'Chưa cấu hình API_BASE_URL.');
  });
}

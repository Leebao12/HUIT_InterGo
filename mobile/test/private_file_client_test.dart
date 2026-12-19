import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';

class _FileAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromBytes(
      Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]),
      HttpStatus.ok,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('downloads a private file with its reason and bearer token', () async {
    final adapter = _FileAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final bytes = await client.getBytes(
      'v1/files/evidence-1',
      idToken: 'admin-token',
      queryParameters: const {'reason': 'Review report evidence'},
    );

    expect(bytes, [0x89, 0x50, 0x4e, 0x47]);
    expect(adapter.request?.responseType, ResponseType.bytes);
    expect(adapter.request?.headers['Authorization'], 'Bearer admin-token');
    expect(
      adapter.request?.uri.queryParameters['reason'],
      'Review report evidence',
    );
  });
}

import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/applications/application_repository.dart';

class _PdfAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromBytes(
      Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
      HttpStatus.ok,
      headers: {
        Headers.contentTypeHeader: ['application/pdf'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('snapshot PDF downloads through the authorized file route', () async {
    final adapter = _PdfAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final bytes = await ApplicationRepository(
      client,
    ).downloadSnapshotPdf(token: 'candidate-token', fileId: 'snapshot-file-1');

    expect(bytes, [0x25, 0x50, 0x44, 0x46]);
    expect(adapter.request?.uri.path, '/api/v1/files/snapshot-file-1');
    expect(adapter.request?.responseType, ResponseType.bytes);
    expect(adapter.request?.headers['Authorization'], 'Bearer candidate-token');
  });
}

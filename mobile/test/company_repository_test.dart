import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/company/company_repository.dart';

class _UploadAdapter implements HttpClientAdapter {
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
        'data': {'id': 'stored-file-1'},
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
    'Company image uploads include purpose, company ID, and private file',
    () async {
      final adapter = _UploadAdapter();
      final client = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      final result = await CompanyRepository(client).uploadImage(
        token: 'recruiter-token',
        companyId: 'company-1',
        purpose: 'COMPANY_LOGO',
        filename: 'logo.png',
        bytes: const [0x89, 0x50, 0x4e, 0x47],
      );

      expect(result['id'], 'stored-file-1');
      expect(adapter.request?.method, 'POST');
      expect(adapter.request?.uri.path, '/api/v1/files');
      expect(
        adapter.request?.headers['Authorization'],
        'Bearer recruiter-token',
      );
      final form = adapter.request?.data as FormData;
      final fields = Map<String, String>.fromEntries(form.fields);
      expect(fields['purpose'], 'COMPANY_LOGO');
      expect(fields['companyId'], 'company-1');
      expect(form.files, hasLength(1));
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'logo.png');
    },
  );
}

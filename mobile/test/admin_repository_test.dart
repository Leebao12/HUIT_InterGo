import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/admin/admin_repository.dart';

class _AdminAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    if (options.method == 'GET' && options.path.endsWith('/companies')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'company-1',
              'name': 'NovaTech Solutions',
              'industryKey': 'TECHNOLOGY',
              'address': 'Ho Chi Minh City',
              'jobCount': 3,
              'currentRecruiter': {
                'id': 'recruiter-1',
                'displayName': 'Synthetic Recruiter',
                'email': 'recruiter@example.test',
                'status': 'ACTIVE',
              },
            },
          ],
          'meta': {'page': 1, 'pageSize': 20, 'total': 1},
          'requestId': 'request-1',
        }),
        HttpStatus.ok,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.method == 'GET' && options.path.endsWith('/recruiters')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'recruiter-2',
              'displayName': 'Target Recruiter',
              'email': 'target@example.test',
              'status': 'ACTIVE',
            },
          ],
          'meta': {'page': 1, 'pageSize': 20, 'total': 1},
          'requestId': 'request-1',
        }),
        HttpStatus.ok,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.method == 'GET' && options.path.endsWith('/users')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'admin-1',
              'displayName': 'Authorized Admin',
              'email': 'admin@example.test',
              'status': 'ACTIVE',
              'canCreateAdmin': true,
            },
          ],
          'meta': {'page': 1, 'pageSize': 20, 'total': 1},
          'requestId': 'request-1',
        }),
        HttpStatus.ok,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.path.endsWith('/permissions')) {
      return ResponseBody.fromString('', HttpStatus.noContent);
    }
    final data = options.path.endsWith('/users')
        ? {'id': 'admin-created', 'email': 'new-admin@example.test'}
        : {
            'companyId': 'company-1',
            'previousOwnerUserId': 'recruiter-1',
            'newOwnerUserId': 'recruiter-2',
          };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data, 'requestId': 'request-1'}),
      options.path.endsWith('/users') ? HttpStatus.created : HttpStatus.ok,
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
    'Company transfer sends the exact Company, owner, and audit reason',
    () async {
      final adapter = _AdminAdapter();
      final client = ApiClient(
        baseUrl: 'https://api.example.test/api',
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
          ..httpClientAdapter = adapter,
      );

      final result = await AdminRepository(client).transferCompany(
        token: 'admin-token',
        companyId: 'company-1',
        newRecruiterUserId: 'recruiter-2',
        reason: 'Approved ownership correction',
      );

      expect(result['newOwnerUserId'], 'recruiter-2');
      expect(adapter.request?.method, 'POST');
      expect(
        adapter.request?.uri.path,
        '/api/v1/admin/companies/company-1/transfer',
      );
      expect(adapter.request?.headers['Authorization'], 'Bearer admin-token');
      expect(adapter.request?.data, {
        'newRecruiterUserId': 'recruiter-2',
        'reason': 'Approved ownership correction',
      });
    },
  );

  test('searches Companies with the current owner for selection', () async {
    final adapter = _AdminAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final result = await AdminRepository(client)
        .searchCompanies(token: 'admin-token', query: 'NovaTech');

    expect(result.items.single['name'], 'NovaTech Solutions');
    expect(adapter.request?.method, 'GET');
    expect(adapter.request?.uri.path, '/api/v1/admin/companies');
    expect(adapter.request?.queryParameters, {
      'q': 'NovaTech',
      'page': 1,
      'pageSize': 20,
    });
  });

  test('searches Recruiters with status and contact details', () async {
    final adapter = _AdminAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final result = await AdminRepository(client)
        .searchRecruiters(token: 'admin-token', query: 'Target');

    expect(result.items.single, containsPair('status', 'ACTIVE'));
    expect(adapter.request?.uri.path, '/api/v1/admin/recruiters');
    expect(adapter.request?.queryParameters['q'], 'Target');
  });

  test('lists Admin status and CAN_CREATE_ADMIN state', () async {
    final adapter = _AdminAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final result = await AdminRepository(client)
        .searchAdmins(token: 'admin-token', query: 'Authorized');

    expect(result.items.single['canCreateAdmin'], isTrue);
    expect(adapter.request?.uri.path, '/api/v1/admin/users');
    expect(adapter.request?.queryParameters['q'], 'Authorized');
  });

  test('Admin creation sends email and reason without a password', () async {
    final adapter = _AdminAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    final result = await AdminRepository(client).createAdmin(
      token: 'admin-token',
      email: 'new-admin@example.test',
      reason: 'Approved support staffing request',
    );

    expect(result['id'], 'admin-created');
    expect(adapter.request?.method, 'POST');
    expect(adapter.request?.uri.path, '/api/v1/admin/users');
    expect(adapter.request?.data, {
      'email': 'new-admin@example.test',
      'reason': 'Approved support staffing request',
    });
  });

  test('capability management sends only CAN_CREATE_ADMIN changes', () async {
    final adapter = _AdminAdapter();
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test/api/'))
        ..httpClientAdapter = adapter,
    );

    await AdminRepository(client).setAdminCreationCapability(
      token: 'admin-token',
      adminUserId: 'admin-2',
      granted: true,
      reason: 'Approved delegated Admin provisioning',
    );

    expect(adapter.request?.method, 'PUT');
    expect(adapter.request?.uri.path, '/api/v1/admin/permissions');
    expect(adapter.request?.data, {
      'adminUserId': 'admin-2',
      'permission': 'CAN_CREATE_ADMIN',
      'granted': true,
      'reason': 'Approved delegated Admin provisioning',
    });
  });
}

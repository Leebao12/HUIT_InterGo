import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/core/network/api_health_client.dart';

void main() {
  test('public browsing and health tolerate a slow server wake-up', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var requests = 0;
    server.listen((request) async {
      requests++;
      await Future<void>.delayed(const Duration(seconds: 16));
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(
          request.uri.path.endsWith('/health')
              ? {'status': 'ok'}
              : {
                  'success': true,
                  'data': [],
                  'meta': {'total': 0},
                },
        ),
      );
      await request.response.close();
    });
    final baseUrl = 'http://127.0.0.1:${server.port}/api';
    final results = await Future.wait<Object>([
      ApiClient(baseUrl: baseUrl).getList('v1/jobs'),
      ApiHealthClient(baseUrl: baseUrl).check(),
    ]);

    expect((results[0] as ApiListResult).items, isEmpty);
    expect((results[1] as ApiHealthResult).isHealthy, isTrue);
    expect(requests, 2);
  });
}

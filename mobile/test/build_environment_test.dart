import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/config/build_environment.dart';

void main() {
  test('local API requires explicit development opt-in', () {
    final local = Uri.parse('http://10.0.2.2:4000/api');
    expect(
      isAllowedApiEndpoint(local, environment: AppEnvironment.development),
      isFalse,
    );
    expect(
      isAllowedApiEndpoint(
        local,
        environment: AppEnvironment.development,
        allowLocal: true,
      ),
      isTrue,
    );
    expect(
      isAllowedApiEndpoint(
        local,
        environment: AppEnvironment.production,
        allowLocal: true,
      ),
      isFalse,
    );
    for (final url in [
      'http://169.254.169.254/api',
      'http://10.0.2.2:4000/api?token=x',
      'http://user@10.0.2.2:4000/api',
    ]) {
      expect(
        isAllowedApiEndpoint(
          Uri.parse(url),
          environment: AppEnvironment.development,
          allowLocal: true,
        ),
        isFalse,
      );
    }
    expect(
      isAllowedApiEndpoint(
        Uri.parse('https://api.interngo.vn/api'),
        environment: AppEnvironment.production,
      ),
      isTrue,
    );
  });
  test('an unconfigured build has no local fallback or demo identity', () {
    expect(BuildEnvironment.apiBaseUrl, isEmpty);
    expect(BuildEnvironment.current, AppEnvironment.production);
    expect(BuildEnvironment.firebaseOptions, isNull);
    expect(BuildEnvironment.isConfigured, isFalse);
  });
  test('rejects local networks, loopback, metadata and placeholder hosts', () {
    for (final host in [
      'localhost',
      'api.localhost',
      '127.0.0.1',
      '127.9.0.1',
      '10.0.2.2',
      '192.168.1.5',
      '172.16.0.2',
      '172.31.255.255',
      '169.254.169.254',
      '100.64.0.1',
      '::1',
      'fc00::1',
      'api.internal',
      'api.local',
      'api.example.com',
      'api.invalid',
    ]) {
      expect(isPublicApiHost(host), isFalse, reason: host);
    }
    expect(isPublicApiHost('interngo-development.onrender.com'), isTrue);
    expect(isPublicApiHost('api.interngo.vn'), isTrue);
  });
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppEnvironment { development, production }

/// Client settings only. No implicit local endpoint or emulator identity.
abstract final class BuildEnvironment {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );
  static const _firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const _firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const _firebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
  );
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static AppEnvironment get current => switch (_environment) {
    'development' => AppEnvironment.development,
    'production' => AppEnvironment.production,
    _ => throw StateError('APP_ENV must be development or production.'),
  };

  static bool get isConfigured {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null ||
        !isAllowedApiEndpoint(
          uri,
          environment: current,
          allowLocal: const bool.fromEnvironment('ALLOW_LOCAL_API'),
        )) {
      return false;
    }
    if (const bool.fromEnvironment('USE_FIREBASE_AUTH_EMULATOR') ||
        const String.fromEnvironment('FIREBASE_AUTH_EMULATOR_HOST')
            .isNotEmpty ||
        const String.fromEnvironment('FIREBASE_STORAGE_EMULATOR_HOST')
            .isNotEmpty) {
      return false;
    }

    // Public browsing does not need Firebase. Production still requires a real
    // Firebase client before the app starts.
    return current == AppEnvironment.development || firebaseOptions != null;
  }

  static FirebaseOptions? get firebaseOptions {
    if (_firebaseApiKey.isEmpty ||
        _firebaseAppId.isEmpty ||
        _firebaseMessagingSenderId.isEmpty ||
        _firebaseProjectId.isEmpty ||
        _firebaseProjectId.startsWith('demo-')) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _firebaseApiKey,
      appId: _firebaseAppId,
      messagingSenderId: _firebaseMessagingSenderId,
      projectId: _firebaseProjectId,
      authDomain: _firebaseAuthDomain.isEmpty ? null : _firebaseAuthDomain,
      storageBucket: _firebaseStorageBucket.isEmpty
          ? null
          : _firebaseStorageBucket,
    );
  }
}

bool isAllowedApiEndpoint(
  Uri uri, {
  required AppEnvironment environment,
  bool allowLocal = false,
}) {
  if (uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.path != '/api') {
    return false;
  }
  if (uri.scheme == 'https' && isPublicApiHost(uri.host)) return true;
  return environment == AppEnvironment.development &&
      allowLocal &&
      uri.scheme == 'http' &&
      const ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host);
}

bool isPublicApiHost(String value) {
  final host = value.toLowerCase().replaceFirst(RegExp(r'\.$'), '');

  if (!host.contains('.') ||
      host.contains(':') ||
      host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.endsWith('.local') ||
      host.endsWith('.internal') ||
      host.endsWith('.test') ||
      host.endsWith('.invalid') ||
      host.endsWith('.example') ||
      RegExp(r'(^|\.)(example\.(com|net|org))$').hasMatch(host)) {
    return false;
  }
  final numbers = host.split('.').map(int.tryParse).toList();
  if (numbers.length == 4 && numbers.every((part) => part != null)) {
    final a = numbers[0]!;
    final b = numbers[1]!;
    if (numbers.any((part) => part! < 0 || part > 255) ||
        a == 0 ||
        a == 10 ||
        a == 127 ||
        a >= 224 ||
        (a == 169 && b == 254) ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        (a == 100 && b >= 64 && b <= 127)) {
      return false;
    }
  }
  return true;
}

final appEnvironmentProvider = Provider<AppEnvironment>(
  (ref) => BuildEnvironment.current,
);
final firebaseInitializationFailedProvider = Provider<bool>((ref) => false);
final firebaseClientConfiguredProvider = Provider<bool>(
  (ref) => Firebase.apps.isNotEmpty,
);

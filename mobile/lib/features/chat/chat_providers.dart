import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'chat_repository.dart';
import 'chat_socket_service.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(apiClientProvider)),
);

final chatSocketServiceProvider = Provider<ChatSocketService>((ref) {
  final service = ChatSocketService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });

  final firebaseUser = ref.watch(firebaseUserProvider).asData?.value;
  if (firebaseUser == null) {
    service.disconnect();
    return service;
  }

  unawaited(() async {
    try {
      final token = await firebaseUser.getIdToken();
      if (token != null && token.isNotEmpty) {
        service.connect(
          token: token,
          tokenProvider: () => firebaseUser.getIdToken(),
        );
      }
    } catch (_) {
      // REST history and reconnect will recover if initial token fetch fails.
    }
  }());

  return service;
});

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'notifications_repository.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);

final unreadNotificationCountProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final firebaseUser = ref.watch(firebaseUserProvider).asData?.value;
  if (firebaseUser == null) return 0;
  try {
    final token = await firebaseUser.getIdToken();
    if (token == null || token.isEmpty) return 0;
    return await ref
        .watch(notificationsRepositoryProvider)
        .unreadCount(token: token);
  } catch (_) {
    return 0;
  }
});

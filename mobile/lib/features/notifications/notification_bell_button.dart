import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'notification_providers.dart';

class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({this.color, super.key});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider).asData?.value ?? 0;
    return IconButton(
      tooltip: 'Thông báo',
      onPressed: () async {
        await context.push('/notifications');
        ref.invalidate(unreadNotificationCountProvider);
      },
      icon: unread > 0
          ? Badge(
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: Icon(Icons.notifications_outlined, color: color),
            )
          : Icon(Icons.notifications_outlined, color: color),
    );
  }
}

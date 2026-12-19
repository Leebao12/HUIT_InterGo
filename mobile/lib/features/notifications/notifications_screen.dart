import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_motion.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import 'notification_models.dart';
import 'notification_providers.dart';

enum _NotificationFilter { all, unread, application, chat, interview, report, jobAlert }

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<NotificationModel> _notifications = const [];
  List<NotificationPreferenceModel> _preferences = const [];
  bool _loading = true;
  String? _error;
  _NotificationFilter _filter = _NotificationFilter.all;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _foregroundSubscription = FirebaseMessaging.onMessage.listen((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<String> _accountToken() async {
    final user = await ref.read(firebaseUserProvider.future);
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  List<NotificationModel> get _visibleNotifications {
    return switch (_filter) {
      _NotificationFilter.all => _notifications,
      _NotificationFilter.unread =>
        _notifications.where((item) => !item.isRead).toList(growable: false),
      _NotificationFilter.application => _byCategory('APPLICATION'),
      _NotificationFilter.chat => _byCategory('CHAT'),
      _NotificationFilter.interview => _byCategory('INTERVIEW'),
      _NotificationFilter.report => _byCategory('REPORT'),
      _NotificationFilter.jobAlert => _byCategory('JOB_ALERT'),
    };
  }

  List<NotificationModel> _byCategory(String category) => _notifications
      .where((item) => item.category == category)
      .toList(growable: false);

  Future<void> _load() async {
    if (mounted && _notifications.isEmpty) setState(() => _loading = true);
    try {
      final token = await _accountToken();
      final repository = ref.read(notificationsRepositoryProvider);
      final results = await Future.wait([
        repository.notifications(token: token),
        repository.preferences(token: token),
      ]);
      final notifications = results[0] as List<NotificationModel>;
      final preferences = results[1] as List<NotificationPreferenceModel>;
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _preferences = preferences;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiFailure
            ? error.message
            : 'Không thể tải thông báo. Vui lòng thử lại.';
        _loading = false;
      });
    }
  }

  Future<void> _togglePreference(
    NotificationPreferenceModel preference,
    bool enabled,
  ) async {
    final previous = _preferences;
    final updated = previous
        .map(
          (item) => item.category == preference.category
              ? NotificationPreferenceModel(
                  category: item.category,
                  pushEnabled: enabled,
                )
              : item,
        )
        .toList(growable: false);
    setState(() => _preferences = updated);
    try {
      final token = await _accountToken();
      final saved = await ref
          .read(notificationsRepositoryProvider)
          .updatePreferences(token: token, preferences: updated);
      if (mounted) setState(() => _preferences = saved);
    } catch (error) {
      if (!mounted) return;
      setState(() => _preferences = previous);
      final message = error is ApiFailure
          ? error.message
          : 'Không thể lưu tùy chọn thông báo.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openNotification(NotificationModel item) async {
    try {
      if (!item.isRead) {
        setState(() {
          _notifications = _notifications
              .map(
                (n) => n.id == item.id
                    ? NotificationModel(
                        id: n.id,
                        category: n.category,
                        eventKey: n.eventKey,
                        title: n.title,
                        body: n.body,
                        resourceType: n.resourceType,
                        resourceId: n.resourceId,
                        createdAt: n.createdAt,
                        isRead: true,
                      )
                    : n,
              )
              .toList(growable: false);
        });
        unawaited(() async {
          try {
            final token = await _accountToken();
            await ref
                .read(notificationsRepositoryProvider)
                .markRead(token: token, notificationId: item.id);
            ref.invalidate(unreadNotificationCountProvider);
          } catch (_) {}
        }());
      }
      if (!mounted) return;
      final role = ref.read(authSessionProvider).asData?.value?.role;
      final resourceId = item.resourceId;
      if (resourceId != null && resourceId.isNotEmpty) {
        final encodedId = Uri.encodeComponent(resourceId);
        if (item.resourceType == 'CONVERSATION') {
          await context.push('/conversations/$encodedId');
        } else if (item.resourceType == 'APPLICATION') {
          if (role == UserRole.recruiter) {
            await context.push('/recruiter/applications/$encodedId');
          } else if (role == UserRole.candidate) {
            await context.push('/candidate/applications/$encodedId');
          }
        } else if (item.resourceType == 'INTERVIEW') {
          if (role == UserRole.recruiter) {
            await context.push('/recruiter/interviews/$encodedId');
          } else if (role == UserRole.candidate) {
            await context.push('/candidate/interviews/$encodedId');
          }
        } else if (item.resourceType == 'REPORT' && role == UserRole.admin) {
          await context.push('/admin/reports/$encodedId');
        } else if (item.resourceType == 'JOB' && role == UserRole.candidate) {
          await context.push('/candidate/jobs/$encodedId');
        }
      }
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiFailure
          ? error.message
          : 'Không thể mở thông báo.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _markAllRead() async {
    final previous = _notifications;
    setState(() {
      _notifications = previous
          .map(
            (n) => n.isRead
                ? n
                : NotificationModel(
                    id: n.id,
                    category: n.category,
                    eventKey: n.eventKey,
                    title: n.title,
                    body: n.body,
                    resourceType: n.resourceType,
                    resourceId: n.resourceId,
                    createdAt: n.createdAt,
                    isRead: true,
                  ),
          )
          .toList(growable: false);
    });
    try {
      final token = await _accountToken();
      await ref.read(notificationsRepositoryProvider).markAllRead(token: token);
      ref.invalidate(unreadNotificationCountProvider);
    } catch (error) {
      if (!mounted) return;
      setState(() => _notifications = previous);
      final message = error is ApiFailure
          ? error.message
          : 'Không thể đánh dấu tất cả đã đọc.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    unawaited(_foregroundSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _notifications.any((item) => !item.isRead);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Đọc tất cả'),
            ),
        ],
      ),
      body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.appColors.primarySurface,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: context.appColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cập nhật của bạn',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${_notifications.length} thông báo · ${_notifications.where((item) => !item.isRead).length} chưa đọc',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              _filterChip(_NotificationFilter.all, 'Tất cả'),
              _filterChip(_NotificationFilter.unread, 'Chưa đọc'),
              _filterChip(_NotificationFilter.application, 'Ứng tuyển'),
              _filterChip(_NotificationFilter.chat, 'Tin nhắn'),
              _filterChip(_NotificationFilter.interview, 'Phỏng vấn'),
              _filterChip(_NotificationFilter.report, 'Báo cáo'),
              _filterChip(_NotificationFilter.jobAlert, 'Việc làm'),
            ],
          ),
        ),
        Card(
          margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: ExpansionTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Tùy chọn thông báo đẩy'),
            subtitle: const Text('Thông báo trong ứng dụng vẫn được lưu.'),
            children: _preferences
                .map(
                  (preference) => SwitchListTile(
                    title: Text(_categoryLabel(preference.category)),
                    value: preference.pushEnabled,
                    onChanged: (enabled) =>
                        _togglePreference(preference, enabled),
                  ),
                )
                .toList(growable: false),
          ),
        ),
        Expanded(
          child: _loading
              ? const ConversationListSkeleton()
              : _error != null
              ? _NotificationError(message: _error!, onRetry: _load)
              : _visibleNotifications.isEmpty
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                    children: [
                      Icon(
                        _filter == _NotificationFilter.unread
                            ? Icons.mark_email_read_outlined
                            : Icons.notifications_none_rounded,
                        size: 48,
                        color: context.appColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _filter == _NotificationFilter.unread
                            ? 'Bạn đã đọc hết thông báo.'
                            : 'Chưa có thông báo trong mục này.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _visibleNotifications.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _visibleNotifications[index];
                      final colors = context.appColors;
                      return StaggeredItem(
                        index: index,
                        child: PressableScale(
                          onTap: () => _openNotification(item),
                          child: Card(
                            color: item.isRead
                                ? colors.surfaceCard
                                : colors.primarySurface,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _openNotification(item),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: item.isRead
                                            ? colors.surfaceMuted
                                            : colors.surfaceCard,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        _categoryIcon(item.category),
                                        color: colors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: item.isRead
                                                  ? FontWeight.w500
                                                  : FontWeight.w700,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item.body,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _notificationDate(item.createdAt),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!item.isRead) ...[
                                      const SizedBox(width: 8),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Icon(
                                          Icons.circle,
                                          size: 9,
                                          color: colors.primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );
  }

  Widget _filterChip(_NotificationFilter filter, String label) {
    final colors = context.appColors;
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = filter),
        selectedColor: colors.primary,
        labelStyle: TextStyle(
          color: selected ? Theme.of(context).colorScheme.onPrimary : colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(
          color: selected ? colors.primary : colors.borderSubtle,
        ),
        backgroundColor: colors.surfaceCard,
      ),
    );
  }

  String _notificationDate(DateTime date) {
    final local = date.toLocal();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} ${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  String _categoryLabel(String value) => switch (value) {
    'APPLICATION' => 'Hồ sơ ứng tuyển',
    'CHAT' => 'Tin nhắn',
    'INTERVIEW' => 'Lịch phỏng vấn',
    'REPORT' => 'Báo cáo',
    'JOB_ALERT' => 'Gợi ý việc làm',
    _ => value,
  };

  IconData _categoryIcon(String value) => switch (value) {
    'APPLICATION' => Icons.description_outlined,
    'CHAT' => Icons.chat_bubble_outline,
    'INTERVIEW' => Icons.event_outlined,
    'REPORT' => Icons.flag_outlined,
    'JOB_ALERT' => Icons.work_outline,
    _ => Icons.notifications_outlined,
  };
}

class _NotificationError extends StatelessWidget {
  const _NotificationError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_navigation_bar.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_providers.dart';
import '../auth/auth_models.dart';
import '../notifications/notification_bell_button.dart';
import 'chat_models.dart';
import 'chat_providers.dart';

class ConversationListScreen extends ConsumerStatefulWidget {
  const ConversationListScreen({super.key});

  @override
  ConsumerState<ConversationListScreen> createState() =>
      _ConversationListScreenState();
}

class _ConversationListScreenState
    extends ConsumerState<ConversationListScreen> {
  late Future<List<ConversationModel>> _conversations;
  StreamSubscription<ChatMessageModel>? _messageSubscription;
  StreamSubscription<void>? _connectedSubscription;

  @override
  void initState() {
    super.initState();
    _conversations = _load();
    final socket = ref.read(chatSocketServiceProvider);
    _messageSubscription = socket.messages.listen((_) {
      if (mounted) unawaited(_refresh());
    });
    _connectedSubscription = socket.connected.listen((_) {
      if (mounted) unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    unawaited(_messageSubscription?.cancel());
    unawaited(_connectedSubscription?.cancel());
    super.dispose();
  }

  Future<List<ConversationModel>> _load() async {
    final firebaseUser = await ref.read(firebaseUserProvider.future);
    final token = await firebaseUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return ref.read(chatRepositoryProvider).conversations(token: token);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _conversations = next;
    });
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(authSessionProvider).asData?.value;
    final isCandidate = account?.role == UserRole.candidate;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tin nhắn'),
        actions: const [NotificationBellButton()],
      ),
      body: FutureBuilder<List<ConversationModel>>(
        future: _conversations,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ConversationListSkeleton();
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            final message = error is ApiFailure
                ? error.message
                : 'Không thể tải tin nhắn. Vui lòng thử lại.';
            return _ConversationError(message: message, onRetry: _refresh);
          }
          final conversations = snapshot.data ?? const <ConversationModel>[];
          if (conversations.isEmpty) {
            return _ConversationEmpty(isCandidate: isCandidate);
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: conversations.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final conversation = conversations[index];
                final title = isCandidate
                    ? conversation.companyName
                    : conversation.candidateName;
                return Card(
                  child: ListTile(
                    minVerticalPadding: 14,
                    leading: CircleAvatar(
                      child: Icon(
                        isCandidate
                            ? Icons.business_outlined
                            : Icons.person_outline,
                      ),
                    ),
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        conversation.jobTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    trailing: conversation.unreadCount > 0
                        ? Badge(label: Text('${conversation.unreadCount}'))
                        : conversation.isReadOnly
                        ? const Icon(Icons.lock_outline, size: 20)
                        : const Icon(Icons.chevron_right),
                    onTap: () async {
                      await context.push('/conversations/${conversation.id}');
                      if (mounted) await _refresh();
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
      bottomNavigationBar: account == null
          ? null
          : InternGoNavigationBar(role: account.role, selectedIndex: 3),
    );
  }
}

class _ConversationEmpty extends StatelessWidget {
  const _ConversationEmpty({required this.isCandidate});

  final bool isCandidate;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.chat_bubble_outline, size: 48),
          const SizedBox(height: 16),
          Text(
            isCandidate
                ? 'Chưa có cuộc trò chuyện'
                : 'Chưa có tin nhắn ứng viên',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            isCandidate
                ? 'Bạn có thể nhắn nhà tuyển dụng từ trang chi tiết công việc.'
                : 'Tin nhắn sẽ xuất hiện khi ứng viên liên hệ về công việc.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _ConversationError extends StatelessWidget {
  const _ConversationError({required this.message, required this.onRetry});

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

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/app_skeletons.dart';
import '../auth/auth_models.dart';
import '../auth/auth_providers.dart';
import '../notifications/notification_bell_button.dart';
import '../../app/theme.dart';
import 'chat_models.dart';
import 'chat_providers.dart';

class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({this.conversationId, this.jobId, super.key})
    : assert(conversationId != null || jobId != null);

  final String? conversationId;
  final String? jobId;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _PendingMessage {
  const _PendingMessage({
    required this.idempotencyKey,
    required this.text,
    required this.createdAt,
    this.replyTo,
    this.isFailed = false,
    this.errorMessage,
  });

  final String idempotencyKey;
  final String text;
  final DateTime createdAt;
  final ChatMessageReplyModel? replyTo;
  final bool isFailed;
  final String? errorMessage;

  _PendingMessage copyWith({bool? isFailed, String? errorMessage}) =>
      _PendingMessage(
        idempotencyKey: idempotencyKey,
        text: text,
        createdAt: createdAt,
        replyTo: replyTo,
        isFailed: isFailed ?? this.isFailed,
        errorMessage: errorMessage,
      );
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();
  ConversationModel? _conversation;
  String? _activeConversationId;
  List<ChatMessageModel> _messages = const [];
  final List<_PendingMessage> _pendingMessages = [];
  ChatMessageModel? _replyingTo;
  String? _peerLastReadMessageId;
  DateTime? _peerLastReadAt;
  String? _currentUserId;
  String? _nextCursor;
  String? _error;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _reconnecting = false;
  StreamSubscription<ChatMessageModel>? _messageSubscription;
  StreamSubscription<ChatMessageModel>? _messageUpdateSubscription;
  StreamSubscription<ChatReadReceipt>? _readReceiptSubscription;
  StreamSubscription<void>? _connectedSubscription;
  StreamSubscription<String>? _socketErrorSubscription;
  StreamSubscription<bool>? _connectionStatusSubscription;

  @override
  void initState() {
    super.initState();
    _attachSocketListeners();
    unawaited(_load());
  }

  Future<String> _requireToken() async {
    final firebaseUser = await ref.read(firebaseUserProvider.future);
    final token = await firebaseUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiFailure(code: 'AUTHENTICATION_REQUIRED', statusCode: 401);
    }
    return token;
  }

  void _attachSocketListeners() {
    final socket = ref.read(chatSocketServiceProvider);
    _messageSubscription = socket.messages.listen(_onLiveMessage);
    _messageUpdateSubscription = socket.messageUpdates.listen(_onMessageUpdated);
    _readReceiptSubscription = socket.readReceipts.listen(_onReadReceipt);
    _connectedSubscription = socket.connected.listen((_) {
      final conversationId = _activeConversationId;
      if (conversationId != null) {
        socket.authorizeConversation(conversationId);
        unawaited(_refreshMessages(conversationId));
      }
    });
    _connectionStatusSubscription = socket.connectionStatus.listen((connected) {
      if (!mounted || _activeConversationId == null) return;
      setState(() => _reconnecting = !connected);
    });
    _socketErrorSubscription = socket.errors.listen((code) {
      if (!mounted) return;
      if (code == 'ACCOUNT_LOCKED' || code == 'AUTHENTICATION_REQUIRED') {
        setState(() => _error = 'Phiên kết nối đã hết hạn. Hãy đăng nhập lại.');
      }
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _requireToken();
      final account = await ref.read(authSessionProvider.future);
      if (account == null) {
        throw const ApiFailure(
          code: 'AUTHENTICATION_REQUIRED',
          statusCode: 401,
        );
      }
      final repository = ref.read(chatRepositoryProvider);
      final conversation = widget.conversationId != null
          ? await repository.conversationById(
              token: token,
              conversationId: widget.conversationId!,
            )
          : await repository.conversationForJob(
              token: token,
              jobId: widget.jobId!,
            );
      if (conversation == null) {
        if (!mounted) return;
        setState(() {
          _currentUserId = account.id;
          _conversation = null;
          _activeConversationId = null;
          _peerLastReadMessageId = null;
          _peerLastReadAt = null;
          _messages = const [];
          _nextCursor = null;
          _loading = false;
        });
        return;
      }
      final page = await repository.messages(
        token: token,
        conversationId: conversation.id,
      );
      final messages = page.messages.reversed.toList(growable: false);
      if (!mounted) return;
      setState(() {
        _currentUserId = account.id;
        _conversation = conversation;
        _activeConversationId = conversation.id;
        _peerLastReadMessageId = conversation.peerLastReadMessageId;
        _peerLastReadAt = conversation.peerLastReadAt;
        _messages = messages;
        _nextCursor = page.nextCursor;
        _loading = false;
      });
      ref.read(chatSocketServiceProvider).authorizeConversation(conversation.id);
      if (messages.isNotEmpty) {
        await _markRead(messages.last.id);
        _scrollToBottom();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _refreshMessages(String conversationId) async {
    try {
      final token = await _requireToken();
      final repository = ref.read(chatRepositoryProvider);
      final page = await repository.messages(
        token: token,
        conversationId: conversationId,
      );
      final conversation = await repository.conversationById(
        token: token,
        conversationId: conversationId,
      );
      if (!mounted) return;
      final byId = <String, ChatMessageModel>{
        for (final message in _messages) message.id: message,
        for (final message in page.messages) message.id: message,
      };
      final merged = byId.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      setState(() {
        _conversation = conversation;
        _peerLastReadMessageId =
            conversation.peerLastReadMessageId ?? _peerLastReadMessageId;
        _peerLastReadAt = conversation.peerLastReadAt ?? _peerLastReadAt;
        _messages = merged;
        _nextCursor = page.nextCursor;
      });
      if (merged.isNotEmpty) await _markRead(merged.last.id);
      _scrollToBottom();
    } catch (_) {
      // REST history is retried when the thread is reopened or refreshed.
    }
  }

  void _onLiveMessage(ChatMessageModel message) {
    if (!mounted || message.conversationId != _conversation?.id) return;
    if (_messages.any((item) => item.id == message.id)) return;
    setState(() {
      _messages = [..._messages, message]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    });
    if (message.senderUserId != _currentUserId) {
      unawaited(_markRead(message.id));
    }
    _scrollToBottom();
  }

  void _onMessageUpdated(ChatMessageModel updated) {
    if (!mounted || updated.conversationId != _conversation?.id) return;
    final index = _messages.indexWhere((item) => item.id == updated.id);
    if (index == -1) return;
    setState(() {
      final next = [..._messages];
      next[index] = updated;
      _messages = next;
    });
  }

  void _onReadReceipt(ChatReadReceipt receipt) {
    if (!mounted ||
        receipt.conversationId != _conversation?.id ||
        receipt.readerUserId == _currentUserId) {
      return;
    }
    setState(() {
      _peerLastReadMessageId = receipt.lastReadMessageId;
      _peerLastReadAt = receipt.lastReadAt;
    });
  }

  Future<void> _markRead(String messageId) async {
    final conversation = _conversation;
    if (conversation == null) return;
    try {
      final token = await _requireToken();
      await ref
          .read(chatRepositoryProvider)
          .markRead(
            token: token,
            conversationId: conversation.id,
            lastReadMessageId: messageId,
          );
    } catch (_) {
      // The next foreground refresh retries the read marker.
    }
  }

  Future<void> _loadOlder() async {
    final conversation = _conversation;
    final cursor = _nextCursor;
    if (conversation == null || cursor == null || _loadingOlder) {
      return;
    }
    setState(() => _loadingOlder = true);
    try {
      final token = await _requireToken();
      final page = await ref
          .read(chatRepositoryProvider)
          .messages(
            token: token,
            conversationId: conversation.id,
            cursor: cursor,
          );
      if (!mounted) return;
      final older = page.messages.reversed.toList(growable: false);
      setState(() {
        _messages = [...older, ..._messages];
        _nextCursor = page.nextCursor;
      });
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _startReply(ChatMessageModel message) {
    if (message.isRecalled || (_conversation?.isReadOnly ?? false)) return;
    setState(() => _replyingTo = message);
    _inputFocusNode.requestFocus();
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _conversation?.isReadOnly == true) return;
    final replying = _replyingTo;
    final pending = _PendingMessage(
      idempotencyKey: _newIdempotencyKey(),
      text: text,
      createdAt: DateTime.now(),
      replyTo: replying == null
          ? null
          : ChatMessageReplyModel(
              id: replying.id,
              senderUserId: replying.senderUserId,
              text: replying.text,
              isRecalled: replying.isRecalled,
            ),
    );
    _textController.clear();
    setState(() {
      _pendingMessages.add(pending);
      _replyingTo = null;
      _error = null;
    });
    _scrollToBottom();
    await _deliverPending(pending);
  }

  Future<void> _retryPending(_PendingMessage pending) async {
    final index = _pendingMessages.indexWhere(
      (item) => item.idempotencyKey == pending.idempotencyKey,
    );
    if (index == -1) return;
    final retrying = pending.copyWith(isFailed: false, errorMessage: null);
    setState(() {
      _pendingMessages[index] = retrying;
      _error = null;
    });
    await _deliverPending(retrying);
  }

  Future<void> _deliverPending(_PendingMessage pending) async {
    try {
      final token = await _requireToken();
      final repository = ref.read(chatRepositoryProvider);
      final message = _activeConversationId == null
          ? await repository.sendToJob(
              token: token,
              jobId: widget.jobId!,
              text: pending.text,
              idempotencyKey: pending.idempotencyKey,
              replyToMessageId: pending.replyTo?.id,
            )
          : await repository.sendToConversation(
              token: token,
              conversationId: _activeConversationId!,
              text: pending.text,
              idempotencyKey: pending.idempotencyKey,
              replyToMessageId: pending.replyTo?.id,
            );
      if (!mounted) return;
      final isFirstConversationMessage = _activeConversationId == null;
      setState(() {
        _pendingMessages.removeWhere(
          (item) => item.idempotencyKey == pending.idempotencyKey,
        );
        if (isFirstConversationMessage) {
          _activeConversationId = message.conversationId;
        }
        if (!_messages.any((item) => item.id == message.id)) {
          _messages = [..._messages, message]
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        }
      });
      _scrollToBottom();
      if (isFirstConversationMessage) {
        final conversation = await repository.conversationById(
          token: token,
          conversationId: message.conversationId,
        );
        if (!mounted) return;
        setState(() => _conversation = conversation);
        ref
            .read(chatSocketServiceProvider)
            .authorizeConversation(conversation.id);
      }
    } catch (error) {
      if (!mounted) return;
      final index = _pendingMessages.indexWhere(
        (item) => item.idempotencyKey == pending.idempotencyKey,
      );
      if (index != -1) {
        setState(() {
          _pendingMessages[index] = _pendingMessages[index].copyWith(
            isFailed: true,
            errorMessage: _errorMessage(error),
          );
        });
      }
      _showError(error);
    }
  }

  Future<void> _recallMessage(ChatMessageModel message) async {
    final conversationId = _activeConversationId;
    if (conversationId == null) return;
    try {
      final token = await _requireToken();
      final updated = await ref
          .read(chatRepositoryProvider)
          .recallMessage(
            token: token,
            conversationId: conversationId,
            messageId: message.id,
          );
      _onMessageUpdated(updated);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteMessageForMe(ChatMessageModel message) async {
    final conversationId = _activeConversationId;
    if (conversationId == null) return;
    final previous = _messages;
    setState(() {
      _messages = _messages.where((item) => item.id != message.id).toList();
    });
    try {
      final token = await _requireToken();
      await ref
          .read(chatRepositoryProvider)
          .deleteMessageForMe(
            token: token,
            conversationId: conversationId,
            messageId: message.id,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages = previous);
      _showError(error);
    }
  }

  void _showMessageActions(ChatMessageModel message, bool isMine) {
    final readOnly = _conversation?.isReadOnly ?? false;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!message.isRecalled && !readOnly)
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Trả lời'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _startReply(message);
                },
              ),
            if (isMine && !message.isRecalled && !readOnly)
              ListTile(
                leading: const Icon(Icons.undo_rounded),
                title: const Text('Thu hồi tin nhắn'),
                subtitle: const Text('Thu hồi cho cả hai phía'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_recallMessage(message));
                },
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(sheetContext).colorScheme.error,
              ),
              title: Text(
                'Xoá ở phía tôi',
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_deleteMessageForMe(message));
              },
            ),
          ],
        ),
      ),
    );
  }

  bool _isMessageSeenByPeer(ChatMessageModel message) {
    if (_peerLastReadMessageId == message.id) return true;
    final seenAt = _peerLastReadAt;
    if (seenAt == null) return false;
    return !message.createdAt.isAfter(seenAt);
  }

  String _senderLabel(String senderUserId) {
    if (senderUserId == _currentUserId) return 'Bạn';
    final conversation = _conversation;
    if (conversation == null) return 'Đối phương';
    return senderUserId == conversation.candidateUserId
        ? conversation.candidateName
        : conversation.companyName;
  }

  String _newIdempotencyKey() {
    const characters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return List.generate(
      32,
      (_) => characters[random.nextInt(characters.length)],
    ).join();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    final message = _errorMessage(error);
    setState(() => _error = message);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object? error) => error is ApiFailure
      ? error.message
      : 'Không thể tải hoặc gửi tin nhắn. Vui lòng thử lại.';

  @override
  void dispose() {
    unawaited(_messageSubscription?.cancel());
    unawaited(_messageUpdateSubscription?.cancel());
    unawaited(_readReceiptSubscription?.cancel());
    unawaited(_connectedSubscription?.cancel());
    unawaited(_socketErrorSubscription?.cancel());
    unawaited(_connectionStatusSubscription?.cancel());
    _textController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(authSessionProvider).asData?.value;
    final title = _conversation == null
        ? 'Tin nhắn nhà tuyển dụng'
        : account?.role == UserRole.candidate
        ? _conversation!.companyName
        : _conversation!.candidateName;
    final readOnly = _conversation?.isReadOnly ?? false;
    final showEmpty = _messages.isEmpty && _pendingMessages.isEmpty;
    final headerCount = _nextCursor == null ? 0 : 1;
    final totalItems =
        headerCount + _messages.length + _pendingMessages.length;

    String? latestMyMessageId;
    if (_pendingMessages.isEmpty) {
      for (var i = _messages.length - 1; i >= 0; i--) {
        if (_messages[i].senderUserId == _currentUserId) {
          latestMyMessageId = _messages[i].id;
          break;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: const [NotificationBellButton()],
      ),
      body: Column(
        children: [
          if (readOnly)
            const MaterialBanner(
              content: Text('Cuộc trò chuyện đã chuyển sang chế độ chỉ xem.'),
              actions: [SizedBox.shrink()],
            ),
          if (_reconnecting && !readOnly)
            Container(
              width: double.infinity,
              color: context.appColors.chatNoticeBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Đang kết nối lại realtime…',
                style: TextStyle(
                  fontSize: 12,
                  color: context.appColors.chatNoticeText,
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: _loading
                ? const ChatThreadSkeleton()
                : showEmpty
                ? const _EmptyThread()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: totalItems,
                    itemBuilder: (context, index) {
                      if (_nextCursor != null && index == 0) {
                        return Center(
                          child: TextButton(
                            onPressed: _loadingOlder ? null : _loadOlder,
                            child: Text(
                              _loadingOlder
                                  ? 'Đang tải…'
                                  : 'Tải tin nhắn cũ hơn',
                            ),
                          ),
                        );
                      }
                      final offset = index - headerCount;
                      if (offset < _messages.length) {
                        final message = _messages[offset];
                        final isMine = message.senderUserId == _currentUserId;
                        final statusText = isMine &&
                                message.id == latestMyMessageId
                            ? (_isMessageSeenByPeer(message)
                                  ? 'Đã xem'
                                  : 'Đã gửi')
                            : null;
                        final bubble = _MessageBubble(
                          message: message,
                          isMine: isMine,
                          statusText: statusText,
                          replySenderName: message.replyTo == null
                              ? null
                              : _senderLabel(message.replyTo!.senderUserId),
                          onLongPress: () =>
                              _showMessageActions(message, isMine),
                        );
                        if (message.isRecalled || readOnly) return bubble;
                        return Dismissible(
                          key: ValueKey('swipe-${message.id}'),
                          direction: isMine
                              ? DismissDirection.endToStart
                              : DismissDirection.startToEnd,
                          dismissThresholds: const {
                            DismissDirection.startToEnd: 0.2,
                            DismissDirection.endToStart: 0.2,
                          },
                          confirmDismiss: (_) async {
                            _startReply(message);
                            return false;
                          },
                          background: Align(
                            alignment: isMine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Icon(
                                Icons.reply_rounded,
                                color: context.appColors.primary,
                              ),
                            ),
                          ),
                          child: bubble,
                        );
                      }
                      final pending =
                          _pendingMessages[offset - _messages.length];
                      return _PendingBubble(
                        pending: pending,
                        replySenderName: pending.replyTo == null
                            ? null
                            : _senderLabel(pending.replyTo!.senderUserId),
                        onRetry: () => _retryPending(pending),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: context.appColors.surfaceCard,
                border: Border(
                  top: BorderSide(color: context.appColors.borderSubtle),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyingTo != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: context.appColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border(
                          left: BorderSide(
                            color: context.appColors.primary,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Đang trả lời ${_senderLabel(_replyingTo!.senderUserId)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.appColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _replyingTo!.text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.appColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Huỷ trả lời',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _replyingTo = null),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          focusNode: _inputFocusNode,
                          enabled: !readOnly,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: readOnly
                                ? 'Chỉ xem lịch sử'
                                : 'Nhập tin nhắn…',
                            filled: true,
                            fillColor: context.appColors.surfaceElevated,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Gửi tin nhắn',
                        onPressed: readOnly ? null : _send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyThread extends StatelessWidget {
  const _EmptyThread();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.forum_outlined, size: 44),
          const SizedBox(height: 12),
          Text(
            'Bắt đầu cuộc trò chuyện',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          const Text(
            'Tin nhắn chỉ được tạo khi bạn gửi nội dung đầu tiên.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    this.statusText,
    this.replySenderName,
    this.onLongPress,
  });

  final ChatMessageModel message;
  final bool isMine;
  final String? statusText;
  final String? replySenderName;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final local = message.createdAt.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    final isRecalled = message.isRecalled;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: onLongPress,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320),
              margin: EdgeInsets.only(bottom: statusText == null ? 10 : 3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isRecalled
                    ? (isMine
                          ? colors.primary.withValues(alpha: 0.14)
                          : colors.surfaceMuted)
                    : (isMine ? colors.chatBubbleOwn : colors.chatBubbleOther),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMine ? 16 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 16),
                ),
                border: isRecalled || !isMine
                    ? Border.all(color: colors.borderSubtle)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!isRecalled && message.replyTo != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isMine
                            ? colors.chatBubbleOwnText.withValues(alpha: 0.16)
                            : colors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          left: BorderSide(
                            color: isMine
                                ? colors.chatBubbleOwnText.withValues(alpha: 0.7)
                                : colors.primary,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            replySenderName ?? '',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isMine
                                  ? colors.chatBubbleOwnText
                                  : colors.primary,
                            ),
                          ),
                          Text(
                            message.replyTo!.isRecalled
                                ? 'Tin nhắn đã được thu hồi'
                                : message.replyTo!.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: message.replyTo!.isRecalled
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              color: isMine
                                  ? colors.chatBubbleOwnText.withValues(alpha: 0.85)
                                  : colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      isRecalled ? 'Tin nhắn đã được thu hồi' : message.text,
                      style: TextStyle(
                        fontStyle: isRecalled
                            ? FontStyle.italic
                            : FontStyle.normal,
                        color: isRecalled
                            ? colors.textSecondary
                            : (isMine
                                  ? colors.chatBubbleOwnText
                                  : colors.chatBubbleOtherText),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    time,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: isRecalled
                          ? colors.textSecondary
                          : (isMine
                                ? colors.chatBubbleOwnText.withValues(alpha: 0.78)
                                : colors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (statusText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, right: 4),
              child: Text(
                statusText!,
                style: TextStyle(
                  fontSize: 11,
                  color: colors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PendingBubble extends StatelessWidget {
  const _PendingBubble({
    required this.pending,
    this.replySenderName,
    required this.onRetry,
  });

  final _PendingMessage pending;
  final String? replySenderName;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: pending.isFailed
              ? colors.dangerSurface
              : colors.chatBubbleOwn.withValues(alpha: 0.72),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (pending.replyTo != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.chatBubbleOwnText.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${replySenderName ?? ''}: ${pending.replyTo!.text}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.chatBubbleOwnText.withValues(alpha: 0.78),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                pending.text,
                style: TextStyle(
                  color: pending.isFailed
                      ? colors.danger
                      : colors.chatBubbleOwnText,
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (pending.isFailed)
              GestureDetector(
                onTap: onRetry,
                child: Text(
                  'Gửi thất bại · Chạm để thử lại',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.danger,
                  ),
                ),
              )
            else
              Text(
                'Đang gửi…',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.chatBubbleOwnText.withValues(alpha: 0.78),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

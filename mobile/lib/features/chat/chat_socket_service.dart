import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../core/config/build_environment.dart';
import 'chat_models.dart';

class ChatSocketService {
  final StreamController<ChatMessageModel> _messages =
      StreamController<ChatMessageModel>.broadcast();
  final StreamController<ChatMessageModel> _messageUpdates =
      StreamController<ChatMessageModel>.broadcast();
  final StreamController<ChatReadReceipt> _readReceipts =
      StreamController<ChatReadReceipt>.broadcast();
  final StreamController<String> _errors = StreamController<String>.broadcast();
  final StreamController<void> _connected = StreamController<void>.broadcast();
  final StreamController<bool> _connectionStatus =
      StreamController<bool>.broadcast();
  socket_io.Socket? _socket;
  bool _isConnected = false;
  String? _activeConversationId;

  Stream<ChatMessageModel> get messages => _messages.stream;
  Stream<ChatMessageModel> get messageUpdates => _messageUpdates.stream;
  Stream<ChatReadReceipt> get readReceipts => _readReceipts.stream;
  Stream<String> get errors => _errors.stream;
  Stream<void> get connected => _connected.stream;
  Stream<bool> get connectionStatus => _connectionStatus.stream;
  bool get isConnected => _isConnected;

  void connect({
    required String token,
    String? conversationId,
    Future<String?> Function()? tokenProvider,
  }) {
    disconnect();
    _activeConversationId = conversationId;
    final baseUrl = BuildEnvironment.apiBaseUrl.trim();
    if (baseUrl.isEmpty) return;
    final baseUri = Uri.tryParse(baseUrl);
    if (baseUri == null || !baseUri.hasAuthority) {
      _errors.add('SERVICE_NOT_CONFIGURED');
      return;
    }
    final apiPath = baseUri.path.replaceFirst(RegExp(r'/api/?$'), '');
    final origin = baseUri.replace(path: apiPath, query: null, fragment: null);
    final options =
        socket_io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .setAuth({'token': token})
            .disableAutoConnect()
            .build()
          ..addAll({'forceNew': true, 'multiplex': false});
    final socket = socket_io.io(origin.toString(), options);
    _socket = socket;

    void setConnected(bool value) {
      _isConnected = value;
      if (!_connectionStatus.isClosed) {
        _connectionStatus.add(value);
      }
    }

    socket.onConnect((_) {
      setConnected(true);
      if (!_connected.isClosed) {
        _connected.add(null);
      }
      final targetConversationId = _activeConversationId;
      if (targetConversationId != null) {
        authorizeConversation(targetConversationId);
      }
    });
    socket.onDisconnect((_) => setConnected(false));
    socket.onReconnectAttempt((_) async {
      if (tokenProvider == null) return;
      try {
        final freshToken = await tokenProvider();
        if (freshToken != null && freshToken.isNotEmpty) {
          socket.auth = {'token': freshToken};
        }
      } catch (_) {
        // Keep the existing token if refresh fails transiently.
      }
    });
    socket.onConnectError((dynamic error) {
      setConnected(false);
      if (!_errors.isClosed) {
        _errors.add(error is Error ? error.toString() : '$error');
      }
    });
    socket.on('chat:message', (dynamic payload) {
      if (payload is Map) {
        try {
          _messages.add(
            ChatMessageModel.fromJson(Map<String, dynamic>.from(payload)),
          );
        } catch (_) {
          if (!_errors.isClosed) _errors.add('INTERNAL_ERROR');
        }
      }
    });
    socket.on('chat:message_updated', (dynamic payload) {
      if (payload is Map) {
        try {
          _messageUpdates.add(
            ChatMessageModel.fromJson(Map<String, dynamic>.from(payload)),
          );
        } catch (_) {
          if (!_errors.isClosed) _errors.add('INTERNAL_ERROR');
        }
      }
    });
    socket.on('chat:read', (dynamic payload) {
      if (payload is Map) {
        try {
          _readReceipts.add(
            ChatReadReceipt.fromJson(Map<String, dynamic>.from(payload)),
          );
        } catch (_) {
          if (!_errors.isClosed) _errors.add('INTERNAL_ERROR');
        }
      }
    });
    socket.connect();
  }

  void authorizeConversation(String conversationId) {
    _activeConversationId = conversationId;
    final socket = _socket;
    if (socket == null || !socket.connected) return;
    socket.emitWithAck(
      'chat:authorize',
      {'conversationId': conversationId},
      ack: (dynamic response) {
        if (response is Map && response['success'] != true) {
          final error = response['error'];
          if (!_errors.isClosed) {
            _errors.add(
              error is Map && error['code'] is String
                  ? error['code'] as String
                  : 'RESOURCE_NOT_FOUND',
            );
          }
        }
      },
    );
  }

  void disconnect() {
    _isConnected = false;
    _activeConversationId = null;
    final socket = _socket;
    _socket = null;
    socket?.dispose();
  }

  Future<void> dispose() async {
    disconnect();
    await _messages.close();
    await _messageUpdates.close();
    await _readReceipts.close();
    await _errors.close();
    await _connected.close();
    await _connectionStatus.close();
  }
}

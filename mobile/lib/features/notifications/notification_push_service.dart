import 'dart:async';
import 'dart:convert';
import 'dart:ui' show VoidCallback;

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_models.dart';
import 'notifications_repository.dart';

class NotificationPushService {
  NotificationPushService({
    required this.messaging,
    required this.localNotifications,
    required this.repository,
    required this.router,
    this.currentRole,
    this.onForegroundMessage,
  });

  static const _channelId = 'interngo_notifications';
  static const _channelName = 'Thông báo InternGo';
  static const _channelDescription =
      'Thông báo tin nhắn, hồ sơ và lịch phỏng vấn.';
  static const _channel = AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.high,
  );

  final FirebaseMessaging messaging;
  final FlutterLocalNotificationsPlugin localNotifications;
  final NotificationsRepository repository;
  final GoRouter router;
  final UserRole? Function()? currentRole;
  final VoidCallback? onForegroundMessage;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  firebase.User? _currentUser;
  String? _registeredToken;
  Future<void>? _initialization;
  int _authRevision = 0;
  bool _disposed = false;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      await localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: _onLocalNotificationOpened,
      );
      await localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      final launchDetails = await localNotifications
          .getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        _openPayload(launchDetails?.notificationResponse?.payload);
      }
    } catch (_) {}

    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      _showForegroundNotification,
    );
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _openRemoteMessage,
    );
    _tokenRefreshSubscription = messaging.onTokenRefresh.listen((token) {
      final user = _currentUser;
      if (user != null) unawaited(_registerToken(user, token, _authRevision));
    });

    try {
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) _openRemoteMessage(initialMessage);
    } catch (_) {}
  }

  Future<void> syncUser(firebase.User? user) async {
    final revision = ++_authRevision;
    await initialize();
    if (_disposed || revision != _authRevision) return;
    if (_currentUser?.uid == user?.uid) {
      if (user != null && _registeredToken == null) {
        await _registerToken(user, null, revision);
      }
      return;
    }

    final previousUser = _currentUser;
    final previousToken = _registeredToken;
    _currentUser = user;
    _registeredToken = null;

    if (previousUser != null && previousToken != null) {
      await _revokeToken(previousUser, previousToken);
    }
    if (user != null && revision == _authRevision) {
      await _registerToken(user, null, revision);
    }
  }

  Future<void> _registerToken(
    firebase.User user,
    String? refreshedToken,
    int revision,
  ) async {
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied ||
          _disposed ||
          revision != _authRevision ||
          _currentUser?.uid != user.uid) {
        return;
      }

      final idToken = await user.getIdToken();
      final deviceToken = refreshedToken ?? await messaging.getToken();
      if (idToken == null || deviceToken == null || deviceToken.isEmpty) return;
      if (_disposed ||
          revision != _authRevision ||
          _currentUser?.uid != user.uid) {
        return;
      }

      await repository.registerDeviceToken(
        token: idToken,
        fcmToken: deviceToken,
      );
      if (revision == _authRevision && _currentUser?.uid == user.uid) {
        _registeredToken = deviceToken;
      }
    } catch (_) {}
  }

  Future<void> _revokeToken(firebase.User user, String deviceToken) async {
    try {
      final idToken = await user.getIdToken();
      if (idToken == null) return;
      await repository.revokeDeviceToken(token: idToken, fcmToken: deviceToken);
    } catch (_) {}
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    onForegroundMessage?.call();
    final notification = message.notification;
    if (notification == null) return;

    try {
      await localNotifications.show(
        id:
            message.messageId?.hashCode ??
            DateTime.now().millisecondsSinceEpoch,
        title: notification.title ?? 'InternGo',
        body: notification.body ?? '',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_notification',
          ),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (_) {}
  }

  void _onLocalNotificationOpened(NotificationResponse response) {
    _openPayload(response.payload);
  }

  void _openRemoteMessage(RemoteMessage message) {
    _openData(message.data);
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      router.push('/notifications');
      return;
    }
    try {
      final data = jsonDecode(payload);
      if (data is Map<String, dynamic>) _openData(data);
    } catch (_) {
      router.push('/notifications');
    }
  }

  void _openData(Map<String, dynamic> data) {
    final resourceType = data['resourceType'];
    final resourceId = data['resourceId'];
    final role = currentRole?.call();
    if (resourceId is String && resourceId.isNotEmpty) {
      final encodedId = Uri.encodeComponent(resourceId);
      if (resourceType == 'CONVERSATION') {
        router.push('/conversations/$encodedId');
        return;
      }
      if (resourceType == 'APPLICATION') {
        if (role == UserRole.recruiter) {
          router.push('/recruiter/applications/$encodedId');
          return;
        }
        if (role == UserRole.candidate) {
          router.push('/candidate/applications/$encodedId');
          return;
        }
      }
      if (resourceType == 'INTERVIEW') {
        if (role == UserRole.recruiter) {
          router.push('/recruiter/interviews/$encodedId');
          return;
        }
        if (role == UserRole.candidate) {
          router.push('/candidate/interviews/$encodedId');
          return;
        }
      }
      if (resourceType == 'REPORT' && role == UserRole.admin) {
        router.push('/admin/reports/$encodedId');
        return;
      }
      if (resourceType == 'JOB' && role == UserRole.candidate) {
        router.push('/candidate/jobs/$encodedId');
        return;
      }
    }
    router.push('/notifications');
  }

  void dispose() {
    _disposed = true;
    unawaited(_foregroundSubscription?.cancel());
    unawaited(_openedSubscription?.cancel());
    unawaited(_tokenRefreshSubscription?.cancel());
  }
}

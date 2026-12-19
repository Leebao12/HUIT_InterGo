import 'auth_models.dart';

final _applicationRoutePattern = RegExp(r'^/candidate/jobs/[^/]+/apply$');

bool _isGuestBrowseRoute(String location) =>
    location == '/' ||
    location == '/candidate' ||
    RegExp(r'^/candidate/jobs/[^/]+$').hasMatch(location);

String? safeApplicationReturnLocation(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      uri.query.isNotEmpty ||
      uri.fragment.isNotEmpty ||
      !_applicationRoutePattern.hasMatch(uri.path)) {
    return null;
  }
  return uri.path;
}

String authRouteWithReturn(String route, String? returnLocation) {
  final safeReturn = safeApplicationReturnLocation(returnLocation);
  if (safeReturn == null) return route;
  return Uri(path: route, queryParameters: {'redirect': safeReturn}).toString();
}

String? authRouteRedirect({
  required String location,
  required bool firebaseConfigured,
  required bool initializationFailed,
  required bool firebaseLoading,
  required bool firebaseFailed,
  required bool authenticated,
  required bool accountLoading,
  required bool accountFailed,
  required AccountSession? account,
  String? redirectLocation,
}) {
  if (!firebaseConfigured || initializationFailed) {
    if (_isGuestBrowseRoute(location)) {
      return location == '/' ? '/candidate' : null;
    }
    return location == '/' ? null : '/';
  }

  if (firebaseLoading) {
    if (_isGuestBrowseRoute(location)) {
      return location == '/' ? '/candidate' : null;
    }
    return location == '/' ? null : '/';
  }
  if (firebaseFailed) {
    if (_isGuestBrowseRoute(location)) {
      return location == '/' ? '/candidate' : null;
    }
    return location == '/auth-error' ? null : '/auth-error';
  }

  const publicRoutes = {'/login', '/register', '/reset-password'};
  if (!authenticated) {
    if (location == '/') return '/candidate';
    if (_isGuestBrowseRoute(location)) return null;
    if (_applicationRoutePattern.hasMatch(location)) {
      return authRouteWithReturn('/login', location);
    }
    return publicRoutes.contains(location) ? null : '/login';
  }

  if (accountLoading) {
    if (location == '/' ||
        location == '/login' ||
        location == '/register' ||
        _isGuestBrowseRoute(location) ||
        _applicationRoutePattern.hasMatch(location)) {
      return null;
    }
    return '/';
  }
  if (accountFailed) {
    if (_isGuestBrowseRoute(location)) return null;
    return location == '/auth-error' ? null : '/auth-error';
  }
  if (account == null) {
    if (_isGuestBrowseRoute(location)) {
      return location == '/' ? '/candidate' : null;
    }
    if (location == '/register') return null;
    final returnTo = _applicationRoutePattern.hasMatch(location)
        ? location
        : redirectLocation;
    return authRouteWithReturn('/register', returnTo);
  }
  if (account.status != AccountStatus.active) {
    return location == '/auth-error' ? null : '/auth-error';
  }

  if (location == '/admin/capabilities' &&
      !account.permissions.contains('CAN_CREATE_ADMIN')) {
    return account.homePath;
  }

  if (location == '/login' || location == '/register') {
    final returnTo = safeApplicationReturnLocation(redirectLocation);
    if (account.role == UserRole.candidate && returnTo != null) {
      return returnTo;
    }
    return account.homePath;
  }

  final isRoleRoute =
      location == account.homePath ||
      location.startsWith('${account.homePath}/');
  final isConversationRoute =
      account.role != UserRole.admin &&
      (location == '/conversations' || location.startsWith('/conversations/'));
  final isNotificationRoute =
      location == '/notifications' || location.startsWith('/notifications/');
  final isVerifyEmailRoute = location == '/verify-email';
  return isRoleRoute ||
          isConversationRoute ||
          isNotificationRoute ||
          isVerifyEmailRoute
      ? null
      : account.homePath;
}

enum UserRole {
  candidate('CANDIDATE', '/candidate'),
  recruiter('RECRUITER', '/recruiter'),
  admin('ADMIN', '/admin');

  const UserRole(this.apiValue, this.homePath);

  final String apiValue;
  final String homePath;

  static UserRole parse(Object? value) => switch (value) {
    'CANDIDATE' => UserRole.candidate,
    'RECRUITER' => UserRole.recruiter,
    'ADMIN' => UserRole.admin,
    _ => throw FormatException('Unknown InternGo role: $value'),
  };
}

enum AccountStatus {
  active('ACTIVE'),
  locked('LOCKED'),
  disabled('DISABLED');

  const AccountStatus(this.apiValue);

  final String apiValue;

  static AccountStatus parse(Object? value) => switch (value) {
    'ACTIVE' => AccountStatus.active,
    'LOCKED' => AccountStatus.locked,
    'DISABLED' => AccountStatus.disabled,
    _ => throw FormatException('Unknown InternGo account status: $value'),
  };
}

class AccountSession {
  const AccountSession({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.status,
    required this.permissions,
    this.emailVerified = false,
  });

  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final AccountStatus status;
  final Set<String> permissions;
  final bool emailVerified;

  String get homePath => role.homePath;

  factory AccountSession.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final displayName = json['displayName'];
    final permissions = json['permissions'];
    if (id is! String ||
        email is! String ||
        displayName is! String ||
        permissions is! List) {
      throw const FormatException(
        'The InternGo account response is incomplete.',
      );
    }

    return AccountSession(
      id: id,
      email: email,
      displayName: displayName,
      role: UserRole.parse(json['role']),
      status: AccountStatus.parse(json['status']),
      permissions: permissions.whereType<String>().toSet(),
      emailVerified: json['emailVerified'] == true,
    );
  }
}

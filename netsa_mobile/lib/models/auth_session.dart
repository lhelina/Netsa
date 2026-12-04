class AuthUser {
  const AuthUser({
    required this.id,
    required this.role,
    this.email,
    this.phoneNumber,
    this.displayName,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String,
    email: json['email'] as String?,
    phoneNumber: json['phone_number'] as String?,
    displayName: json['display_name'] as String?,
    role: (json['role'] as String?) ?? 'USER',
  );

  final String id;
  final String? email;
  final String? phoneNumber;
  final String? displayName;
  final String role;

  bool get isOrganization => role == 'ORGANIZATION';
}

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    accessToken: json['access_token'] as String,
    user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
  );

  final String accessToken;
  final AuthUser user;
}

class UserProfile {
  final String? id;
  final String nim;
  final String fullName;
  final String? email;
  final String? role;
  final String? accountStatus;
  final String? avatarUrl;

  const UserProfile({
    this.id,
    required this.nim,
    required this.fullName,
    this.email,
    this.role,
    this.accountStatus,
    this.avatarUrl,
  });

  bool get isAdmin => role == 'admin';
  bool get isActive => accountStatus == 'active';

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id']?.toString(),
      nim: map['nim'] ?? '',
      fullName: map['full_name'] ?? '',
      email: map['email']?.toString(),
      role: map['role']?.toString(),
      accountStatus: map['account_status']?.toString(),
      avatarUrl: map['avatar_url']?.toString(),
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) =>
      UserProfile.fromMap(json);
}

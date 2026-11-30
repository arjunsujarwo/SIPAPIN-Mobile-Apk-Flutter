class Student {
  final String id;
  final String nim;
  final String fullName;
  final String role;
  final String accountStatus;
  final DateTime? createdAt;

  const Student({
    required this.id,
    required this.nim,
    required this.fullName,
    required this.role,
    required this.accountStatus,
    this.createdAt,
  });

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id'] as String,
      nim: map['nim'] as String,
      fullName: map['full_name'] as String,
      role: map['role'] as String,
      accountStatus: map['account_status'] as String,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'].toString()),
    );
  }

  bool get isAdmin => role == 'admin';
  bool get isActive => accountStatus == 'active';
}

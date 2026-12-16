class UserModel {
  final String id;
  final String name;
  final String email;
  final String mobile;
  final String role;
  final bool isActive;
  final String? avatarUrl;
  final DateTime? lastActiveAt;
  final DateTime? createdAt;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.mobile,
    this.role = 'user',
    this.isActive = true,
    this.avatarUrl,
    this.lastActiveAt,
    this.createdAt,
  });

  bool get isAdmin => role.toLowerCase() == 'admin';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final created = json['createdAt'] ?? json['created_at'];
    final lastActive = json['lastActiveAt'] ?? json['last_active_at'];
    final rawAvatar = (json['avatarUrl'] ?? json['avatar_url'])?.toString().trim();
    return UserModel(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      mobile: json['mobile'] ?? '',
      role: (json['role'] ?? 'user').toString().toLowerCase(),
      isActive: json['isActive'] ?? json['is_active'] ?? true,
      avatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? rawAvatar : null,
      lastActiveAt: lastActive != null ? DateTime.tryParse(lastActive.toString()) : null,
      createdAt: created != null ? DateTime.tryParse(created.toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'mobile': mobile,
      'role': role,
      'isActive': isActive,
      'avatarUrl': avatarUrl,
      'lastActiveAt': lastActiveAt?.toIso8601String(),
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}

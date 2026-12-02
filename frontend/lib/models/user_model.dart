class UserModel {
  final String id;
  final String name;
  final String email;
  final String mobile;
  final DateTime? createdAt;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.mobile,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final created = json['createdAt'] ?? json['created_at'];
    return UserModel(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      mobile: json['mobile'] ?? '',
      createdAt: created != null ? DateTime.tryParse(created.toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'mobile': mobile,
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}

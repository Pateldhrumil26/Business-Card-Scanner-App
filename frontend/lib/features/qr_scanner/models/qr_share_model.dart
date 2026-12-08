class QrShareModel {
  final String id;
  final String category;
  final String title;
  final Map<String, dynamic> sharedData;
  final String linkType; // 'public' | 'one_time'
  final DateTime? expiresAt;
  final DateTime? usedAt;
  final DateTime? revokedAt;
  final DateTime createdAt;
  final String? shareUrl;

  const QrShareModel({
    required this.id,
    required this.category,
    required this.title,
    this.sharedData = const {},
    required this.linkType,
    this.expiresAt,
    this.usedAt,
    this.revokedAt,
    required this.createdAt,
    this.shareUrl,
  });

  bool get isRevoked => revokedAt != null;
  bool get isUsed => linkType == 'one_time' && usedAt != null;
  bool get isExpired =>
      expiresAt != null && expiresAt!.isBefore(DateTime.now());
  bool get isActive => !isRevoked && !isUsed && !isExpired;

  String get statusLabel {
    if (isRevoked) return 'Revoked';
    if (isUsed) return 'Used';
    if (isExpired) return 'Expired';
    return 'Active';
  }

  factory QrShareModel.fromJson(Map<String, dynamic> json) {
    final rawData = json['shared_data'];
    return QrShareModel(
      id: (json['id'] ?? json['shareId'] ?? '').toString(),
      category: (json['category'] ?? 'text').toString(),
      title: (json['title'] ?? '').toString(),
      sharedData: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{},
      linkType: (json['link_type'] ?? json['linkType'] ?? 'public').toString(),
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : (json['expiresAt'] != null
              ? DateTime.tryParse(json['expiresAt'].toString())
              : null),
      usedAt: json['used_at'] != null
          ? DateTime.tryParse(json['used_at'].toString())
          : null,
      revokedAt: json['revoked_at'] != null
          ? DateTime.tryParse(json['revoked_at'].toString())
          : null,
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      shareUrl: json['shareUrl']?.toString(),
    );
  }
}

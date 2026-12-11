import 'package:frontend/core/utils/local_card_parser.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';

enum AdminDateRangePreset {
  all,
  today,
  yesterday,
  last7Days,
  last30Days,
  thisMonth,
  custom,
}

extension AdminDateRangePresetExt on AdminDateRangePreset {
  String get label {
    switch (this) {
      case AdminDateRangePreset.all:
        return 'All Time';
      case AdminDateRangePreset.today:
        return 'Today';
      case AdminDateRangePreset.yesterday:
        return 'Yesterday';
      case AdminDateRangePreset.last7Days:
        return 'Last 7 Days';
      case AdminDateRangePreset.last30Days:
        return 'Last 30 Days';
      case AdminDateRangePreset.thisMonth:
        return 'This Month';
      case AdminDateRangePreset.custom:
        return 'Custom Range';
    }
  }
}

class AdminRecentUserActivity {
  final String id;
  final String name;
  final String email;
  final bool isActive;
  final String role;
  final int scannedCardsCount;
  final DateTime? latestScanDate;

  AdminRecentUserActivity({
    required this.id,
    required this.name,
    required this.email,
    required this.isActive,
    required this.role,
    required this.scannedCardsCount,
    this.latestScanDate,
  });

  factory AdminRecentUserActivity.fromJson(Map<String, dynamic> json) {
    final latest = json['latestScanDate'] ?? json['latest_scan_date'];
    return AdminRecentUserActivity(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      isActive: json['isActive'] ?? json['is_active'] ?? true,
      role: (json['role'] ?? 'user').toString(),
      scannedCardsCount: (json['scannedCardsCount'] ?? 0) as int,
      latestScanDate: latest != null ? DateTime.tryParse(latest.toString()) : null,
    );
  }
}

class AdminDashboardStats {
  final int totalUsers;
  final int activeUsers;
  final int totalScannedCards;
  final int totalContacts;
  final int recentScansCount;
  final List<AdminRecentUserActivity> recentActivity;

  AdminDashboardStats({
    this.totalUsers = 0,
    this.activeUsers = 0,
    this.totalScannedCards = 0,
    this.totalContacts = 0,
    this.recentScansCount = 0,
    this.recentActivity = const [],
  });

  factory AdminDashboardStats.fromJson(Map<String, dynamic> json) {
    final rawActivity = json['recentActivity'] as List? ?? [];
    return AdminDashboardStats(
      totalUsers: (json['totalUsers'] ?? 0) as int,
      activeUsers: (json['activeUsers'] ?? 0) as int,
      totalScannedCards: (json['totalScannedCards'] ?? 0) as int,
      totalContacts: (json['totalContacts'] ?? 0) as int,
      recentScansCount: (json['recentScansCount'] ?? 0) as int,
      recentActivity: rawActivity
          .map((e) => AdminRecentUserActivity.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class AdminUserSummary {
  final String id;
  final String name;
  final String email;
  final String mobile;
  final String role;
  final bool isActive;
  final String geminiApiKey;
  final int totalCards;
  final int totalContacts;
  final DateTime? createdAt;
  final DateTime? lastActiveAt;

  AdminUserSummary({
    required this.id,
    required this.name,
    required this.email,
    required this.mobile,
    this.role = 'user',
    this.isActive = true,
    this.geminiApiKey = '',
    this.totalCards = 0,
    this.totalContacts = 0,
    this.createdAt,
    this.lastActiveAt,
  });

  bool get isAdmin => role.toLowerCase() == 'admin';

  factory AdminUserSummary.fromJson(Map<String, dynamic> json) {
    final created = json['createdAt'] ?? json['created_at'];
    final lastActive = json['lastActiveAt'] ?? json['last_active_at'];
    return AdminUserSummary(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      mobile: (json['mobile'] ?? '').toString(),
      role: (json['role'] ?? 'user').toString(),
      isActive: json['isActive'] ?? json['is_active'] ?? true,
      geminiApiKey: (json['geminiApiKey'] ?? json['gemini_api_key'] ?? '').toString(),
      totalCards: (json['totalCards'] ?? 0) as int,
      totalContacts: (json['totalContacts'] ?? 0) as int,
      createdAt: created != null ? DateTime.tryParse(created.toString()) : null,
      lastActiveAt: lastActive != null ? DateTime.tryParse(lastActive.toString()) : null,
    );
  }

  AdminUserSummary copyWith({
    String? name,
    String? mobile,
    bool? isActive,
    String? geminiApiKey,
  }) {
    return AdminUserSummary(
      id: id,
      name: name ?? this.name,
      email: email,
      mobile: mobile ?? this.mobile,
      role: role,
      isActive: isActive ?? this.isActive,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      totalCards: totalCards,
      totalContacts: totalContacts,
      createdAt: createdAt,
      lastActiveAt: lastActiveAt,
    );
  }
}

class AdminScannedCardItem {
  final String cardId;
  final String userId;
  final String ownerName;
  final String ownerEmail;
  final String originalImage;
  final String backImage;
  final String extractedText;
  final String processingStatus;
  final DateTime? createdAt;
  final ContactModel? contact;

  AdminScannedCardItem({
    required this.cardId,
    required this.userId,
    this.ownerName = '',
    this.ownerEmail = '',
    required this.originalImage,
    this.backImage = '',
    this.extractedText = '',
    this.processingStatus = 'completed',
    this.createdAt,
    this.contact,
  });

  Map<String, dynamic> get _parsedOcr {
    if (extractedText.trim().isEmpty) return const {};
    return LocalCardParser.parse(extractedText);
  }

  String get displayPersonName {
    if (contact != null && contact!.personName.trim().isNotEmpty) {
      return contact!.personName.trim();
    }
    final parsed = _parsedOcr;
    final person = (parsed['personName'] ?? '').toString().trim();
    if (person.isNotEmpty) return person;
    final company = (parsed['companyName'] ?? '').toString().trim();
    if (company.isNotEmpty) return company;
    return 'Scanned Card';
  }

  String get displayCompany {
    if (contact != null && contact!.companyName.trim().isNotEmpty) {
      return contact!.companyName.trim();
    }
    return (_parsedOcr['companyName'] ?? '').toString().trim();
  }

  String get displayDesignation => contact?.designation ?? '';

  String get displayPhone {
    if (contact != null && contact!.phone.trim().isNotEmpty) {
      return contact!.phone.trim();
    }
    return (_parsedOcr['phone'] ?? '').toString().trim();
  }

  String get displayEmail {
    if (contact != null && contact!.email.trim().isNotEmpty) {
      return contact!.email.trim();
    }
    return (_parsedOcr['email'] ?? '').toString().trim();
  }

  String get displayCity {
    if (contact != null && contact!.city.trim().isNotEmpty) {
      return contact!.city.trim();
    }
    return (_parsedOcr['city'] ?? '').toString().trim();
  }
}

class QrFieldItem {
  final String label;
  final String value;

  const QrFieldItem({required this.label, required this.value});

  factory QrFieldItem.fromJson(Map<String, dynamic> json) {
    return QrFieldItem(
      label: (json['label'] ?? '').toString(),
      value: (json['value'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'value': value,
      };
}

class QrContactMapping {
  final String fullName;
  final String company;
  final String jobTitle;
  final String phone;
  final String email;
  final String website;
  final String address;
  final String notes;

  const QrContactMapping({
    this.fullName = '',
    this.company = '',
    this.jobTitle = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.notes = '',
  });

  bool get hasAnyContactData =>
      fullName.isNotEmpty ||
      phone.isNotEmpty ||
      email.isNotEmpty ||
      company.isNotEmpty;

  factory QrContactMapping.fromJson(Map<String, dynamic> json) {
    return QrContactMapping(
      fullName: (json['full_name'] ?? '').toString().trim(),
      company: (json['company'] ?? '').toString().trim(),
      jobTitle: (json['job_title'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      website: (json['website'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      notes: (json['notes'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'full_name': fullName,
        'company': company,
        'job_title': jobTitle,
        'phone': phone,
        'email': email,
        'website': website,
        'address': address,
        'notes': notes,
      };
}

class QrExtractionModel {
  final String category;
  final String title;
  final String subtitle;
  final List<QrFieldItem> fields;
  final QrContactMapping contactMapping;
  final bool usedAi;

  const QrExtractionModel({
    required this.category,
    required this.title,
    required this.subtitle,
    this.fields = const [],
    this.contactMapping = const QrContactMapping(),
    this.usedAi = false,
  });

  factory QrExtractionModel.fromJson(
    Map<String, dynamic> json, {
    bool usedAi = false,
  }) {
    final rawFields = json['fields'];
    final fields = rawFields is List
        ? rawFields
            .whereType<Map>()
            .map((e) => QrFieldItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <QrFieldItem>[];

    final cmRaw = json['contact_mapping'];
    final contactMapping = cmRaw is Map
        ? QrContactMapping.fromJson(Map<String, dynamic>.from(cmRaw))
        : const QrContactMapping();

    return QrExtractionModel(
      category: (json['category'] ?? 'text').toString(),
      title: (json['title'] ?? 'Scanned Code').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      fields: fields,
      contactMapping: contactMapping,
      usedAi: usedAi,
    );
  }

  Map<String, dynamic> toJson() => {
        'category': category,
        'title': title,
        'subtitle': subtitle,
        'fields': fields.map((f) => f.toJson()).toList(),
        'contact_mapping': contactMapping.toJson(),
      };
}

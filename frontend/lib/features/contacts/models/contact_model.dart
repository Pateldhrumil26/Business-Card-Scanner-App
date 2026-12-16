class DetectedPerson {
  final String name;
  final String designation;
  final String phone;
  final String email;

  DetectedPerson({
    required this.name,
    this.designation = '',
    this.phone = '',
    this.email = '',
  });

  factory DetectedPerson.fromJson(Map<String, dynamic> json) {
    return DetectedPerson(
      name: json['name'] ?? '',
      designation: json['designation'] ?? '',
      phone: json['phone'] ?? '',
      email: json['email'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'designation': designation,
      'phone': phone,
      'email': email,
    };
  }
}

class ContactModel {
  final String id;
  final String? businessCardId;
  final String? cardImageUrl;
  final String? backImageUrl;
  final String personName;
  final String companyName;
  final String designation;
  final String phone;
  final String alternativePhone;
  final String email;
  final String website;
  final String address;
  final String city;
  final String state;
  final String country;
  final String gstNumber;
  final String category;
  final String folderName;
  final String servicesOffered;
  final String notes;
  final bool hasMultiplePersons;
  final List<DetectedPerson> detectedPersons;
  final DateTime? createdAt;

  ContactModel({
    required this.id,
    this.businessCardId,
    this.cardImageUrl,
    this.backImageUrl,
    required this.personName,
    this.companyName = '',
    this.designation = '',
    this.phone = '',
    this.alternativePhone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.country = 'India',
    this.gstNumber = '',
    this.category = 'Business',
    this.folderName = '',
    this.servicesOffered = '',
    this.notes = '',
    this.hasMultiplePersons = false,
    this.detectedPersons = const [],
    this.createdAt,
  });

  factory ContactModel.fromJson(Map<String, dynamic> json) {
    String? cardImg;
    String? backImg;
    String? cardId;

    final rawCard = json['businessCardId'] ?? json['business_card_id'] ?? json['business_cards'];
    if (rawCard != null) {
      if (rawCard is Map<String, dynamic>) {
        cardImg = rawCard['originalImage'] ?? rawCard['original_image'];
        backImg = rawCard['backImage'] ?? rawCard['back_image'];
        cardId = rawCard['_id'] ?? rawCard['id'];
      } else if (rawCard is String) {
        cardId = rawCard;
      }
    }

    final List<DetectedPerson> persons = [];
    if (json['detectedPersons'] != null && json['detectedPersons'] is List) {
      for (final p in json['detectedPersons']) {
        if (p is Map<String, dynamic>) {
          persons.add(DetectedPerson.fromJson(p));
        }
      }
    }

    final created = json['createdAt'] ?? json['created_at'];

    return ContactModel(
      id: json['_id'] ?? json['id'] ?? '',
      businessCardId: cardId,
      cardImageUrl: cardImg ?? json['cardImageUrl'] ?? json['card_image_url'],
      backImageUrl: backImg ?? json['backImageUrl'] ?? json['back_image_url'],
      personName: json['personName'] ?? json['person_name'] ?? '',
      companyName: json['companyName'] ?? json['company_name'] ?? '',
      designation: json['designation'] ?? '',
      phone: json['phone'] ?? '',
      alternativePhone: json['alternativePhone'] ?? json['alternative_phone'] ?? '',
      email: json['email'] ?? '',
      website: json['website'] ?? '',
      address: json['address'] ?? '',
      city: json['city'] ?? '',
      state: json['state'] ?? '',
      country: json['country'] ?? 'India',
      gstNumber: json['gstNumber'] ?? json['gst_number'] ?? '',
      category: json['category'] ?? 'Business',
      folderName: (json['folderName'] ?? json['folder_name'] ?? '').toString(),
      servicesOffered: json['servicesOffered'] ?? json['services_offered'] ?? '',
      notes: json['notes'] ?? '',
      hasMultiplePersons: json['hasMultiplePersons'] == true || persons.length >= 2,
      detectedPersons: persons,
      createdAt: created != null ? DateTime.tryParse(created.toString()) : null,
    );
  }

  /// Convert to Supabase Postgres snake_case payload
  Map<String, dynamic> toSupabaseJson(String userId) {
    return {
      'user_id': userId,
      'person_name': personName,
      'company_name': companyName,
      'designation': designation,
      'phone': phone,
      'alternative_phone': alternativePhone,
      'email': email,
      'website': website,
      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'gst_number': gstNumber,
      'category': category,
      'folder_name': folderName.trim().isNotEmpty ? folderName.trim() : null,
      'services_offered': servicesOffered,
      'notes': notes,
      if (businessCardId != null && businessCardId!.isNotEmpty) 'business_card_id': businessCardId,
      if (cardImageUrl != null && cardImageUrl!.isNotEmpty) 'card_image_url': cardImageUrl,
      if (backImageUrl != null && backImageUrl!.isNotEmpty) 'back_image_url': backImageUrl,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'personName': personName,
      'companyName': companyName,
      'designation': designation,
      'phone': phone,
      'alternativePhone': alternativePhone,
      'email': email,
      'website': website,
      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'gstNumber': gstNumber,
      'category': category,
      'servicesOffered': servicesOffered,
      'notes': notes,
      if (businessCardId != null) 'businessCardId': businessCardId,
      if (cardImageUrl != null && cardImageUrl!.isNotEmpty) 'cardImageUrl': cardImageUrl,
      if (backImageUrl != null && backImageUrl!.isNotEmpty) 'backImageUrl': backImageUrl,
    };
  }

  ContactModel copyWith({
    String? id,
    String? businessCardId,
    String? cardImageUrl,
    String? backImageUrl,
    String? personName,
    String? companyName,
    String? designation,
    String? phone,
    String? alternativePhone,
    String? email,
    String? website,
    String? address,
    String? city,
    String? state,
    String? country,
    String? gstNumber,
    String? category,
    String? folderName,
    String? servicesOffered,
    String? notes,
    bool? hasMultiplePersons,
    List<DetectedPerson>? detectedPersons,
    DateTime? createdAt,
  }) {
    return ContactModel(
      id: id ?? this.id,
      businessCardId: businessCardId ?? this.businessCardId,
      cardImageUrl: cardImageUrl ?? this.cardImageUrl,
      backImageUrl: backImageUrl ?? this.backImageUrl,
      personName: personName ?? this.personName,
      companyName: companyName ?? this.companyName,
      designation: designation ?? this.designation,
      phone: phone ?? this.phone,
      alternativePhone: alternativePhone ?? this.alternativePhone,
      email: email ?? this.email,
      website: website ?? this.website,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      country: country ?? this.country,
      gstNumber: gstNumber ?? this.gstNumber,
      category: category ?? this.category,
      folderName: folderName ?? this.folderName,
      servicesOffered: servicesOffered ?? this.servicesOffered,
      notes: notes ?? this.notes,
      hasMultiplePersons: hasMultiplePersons ?? this.hasMultiplePersons,
      detectedPersons: detectedPersons ?? this.detectedPersons,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

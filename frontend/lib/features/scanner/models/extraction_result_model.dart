import 'package:frontend/features/contacts/models/contact_model.dart';

class ExtractionConfidence {
  final double overall;
  final double personName;
  final double companyName;
  final double phoneNumbers;
  final double emailAddresses;

  const ExtractionConfidence({
    this.overall = 0.0,
    this.personName = 0.0,
    this.companyName = 0.0,
    this.phoneNumbers = 0.0,
    this.emailAddresses = 0.0,
  });

  static double _parseDouble(dynamic val) {
    if (val is num) return val.toDouble().clamp(0.0, 1.0);
    final parsed = double.tryParse(val?.toString() ?? '');
    return (parsed ?? 0.0).clamp(0.0, 1.0);
  }

  factory ExtractionConfidence.fromJson(Map<String, dynamic> json) {
    return ExtractionConfidence(
      overall: _parseDouble(json['overall']),
      personName: _parseDouble(json['person_name'] ?? json['personName']),
      companyName: _parseDouble(json['company_name'] ?? json['companyName']),
      phoneNumbers: _parseDouble(json['phone_numbers'] ?? json['phoneNumbers']),
      emailAddresses: _parseDouble(json['email_addresses'] ?? json['emailAddresses']),
    );
  }
}

class ExtractedCardContact {
  final String? personName;
  final String? designation;
  final String? companyName;
  final List<String> phoneNumbers;
  final List<String> emailAddresses;
  final String? website;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? pincode;
  final String? gstNumber;
  final List<String> services;
  final List<String> socialLinks;
  final ExtractionConfidence confidence;

  const ExtractedCardContact({
    this.personName,
    this.designation,
    this.companyName,
    this.phoneNumbers = const [],
    this.emailAddresses = const [],
    this.website,
    this.address,
    this.city,
    this.state,
    this.country,
    this.pincode,
    this.gstNumber,
    this.services = const [],
    this.socialLinks = const [],
    this.confidence = const ExtractionConfidence(),
  });

  static String? _cleanStr(dynamic val) {
    if (val == null) return null;
    final s = val.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
  }

  static List<String> _cleanList(dynamic val) {
    if (val is! List) return const [];
    return val
        .map((e) => _cleanStr(e))
        .whereType<String>()
        .toList();
  }

  factory ExtractedCardContact.fromJson(Map<String, dynamic> json) {
    final confMap = json['confidence'] is Map
        ? Map<String, dynamic>.from(json['confidence'])
        : const <String, dynamic>{};

    return ExtractedCardContact(
      personName: _cleanStr(json['person_name'] ?? json['personName']),
      designation: _cleanStr(json['designation']),
      companyName: _cleanStr(json['company_name'] ?? json['companyName']),
      phoneNumbers: _cleanList(json['phone_numbers'] ?? json['phoneNumbers']),
      emailAddresses: _cleanList(json['email_addresses'] ?? json['emailAddresses']),
      website: _cleanStr(json['website']),
      address: _cleanStr(json['address']),
      city: _cleanStr(json['city']),
      state: _cleanStr(json['state']),
      country: _cleanStr(json['country']),
      pincode: _cleanStr(json['pincode']),
      gstNumber: _cleanStr(json['gst_number'] ?? json['gstNumber']),
      services: _cleanList(json['services']),
      socialLinks: _cleanList(json['social_links'] ?? json['socialLinks']),
      confidence: ExtractionConfidence.fromJson(confMap),
    );
  }
}

class CardExtractionResponse {
  final bool success;
  final String extractionMethod; // 'gemini' | 'local_parser'
  final String? model;
  final bool quotaExceeded;
  final List<ExtractedCardContact> contacts;
  final List<String> warnings;

  const CardExtractionResponse({
    this.success = true,
    this.extractionMethod = 'local_parser',
    this.model,
    this.quotaExceeded = false,
    this.contacts = const [],
    this.warnings = const [],
  });

  bool get usedGemini => extractionMethod == 'gemini';

  ExtractionConfidence get primaryConfidence =>
      contacts.isNotEmpty ? contacts.first.confidence : const ExtractionConfidence();

  List<String> computeMissingFields() {
    if (contacts.isEmpty) {
      return const ['personName', 'companyName', 'phone', 'email', 'address'];
    }
    final c = contacts.first;
    final missing = <String>[];
    if (c.personName == null || c.personName!.isEmpty) missing.add('personName');
    if (c.companyName == null || c.companyName!.isEmpty) missing.add('companyName');
    if (c.phoneNumbers.isEmpty) missing.add('phone');
    if (c.emailAddresses.isEmpty) missing.add('email');
    if (c.address == null || c.address!.isEmpty) missing.add('address');
    return missing;
  }

  ContactModel toContactModel({
    String? businessCardId,
    String? cardImageUrl,
    String? backImageUrl,
    String notes = '',
  }) {
    if (contacts.isEmpty) {
      return ContactModel(
        id: '',
        businessCardId: businessCardId,
        cardImageUrl: cardImageUrl,
        backImageUrl: backImageUrl,
        personName: '',
        notes: notes,
      );
    }

    final primary = contacts.first;
    final extraEmails = primary.emailAddresses.length > 1
        ? 'Extra emails: ${primary.emailAddresses.skip(1).join(', ')}'
        : '';
    final socialNote = primary.socialLinks.isNotEmpty
        ? 'Social: ${primary.socialLinks.join(', ')}'
        : '';
    final fullAddress = [
      if (primary.address != null && primary.address!.isNotEmpty) primary.address!,
      if (primary.pincode != null && primary.pincode!.isNotEmpty && !(primary.address ?? '').contains(primary.pincode!))
        primary.pincode!,
    ].join(' - ');

    final combinedNotes = [
      if (notes.trim().isNotEmpty) notes.trim(),
      if (extraEmails.isNotEmpty) extraEmails,
      if (socialNote.isNotEmpty) socialNote,
    ].join('\n');

    final detected = contacts
        .map((c) => DetectedPerson(
              name: c.personName ?? '',
              designation: c.designation ?? '',
              phone: c.phoneNumbers.isNotEmpty ? c.phoneNumbers.first : '',
              email: c.emailAddresses.isNotEmpty ? c.emailAddresses.first : '',
            ))
        .toList();

    return ContactModel(
      id: '',
      businessCardId: businessCardId,
      cardImageUrl: cardImageUrl,
      backImageUrl: backImageUrl,
      personName: primary.personName ?? '',
      companyName: primary.companyName ?? '',
      designation: primary.designation ?? '',
      phone: primary.phoneNumbers.isNotEmpty ? primary.phoneNumbers.first : '',
      alternativePhone: primary.phoneNumbers.length > 1 ? primary.phoneNumbers[1] : '',
      email: primary.emailAddresses.isNotEmpty ? primary.emailAddresses.first : '',
      website: primary.website ?? '',
      address: fullAddress,
      city: primary.city ?? '',
      state: primary.state ?? '',
      country: primary.country ?? 'India',
      gstNumber: primary.gstNumber ?? '',
      category: 'Business',
      servicesOffered: primary.services.join(', '),
      notes: combinedNotes,
      hasMultiplePersons: contacts.length >= 2,
      detectedPersons: detected,
    );
  }

  factory CardExtractionResponse.fromEdgeJson(Map<String, dynamic> json) {
    final rawContacts = json['contacts'] is List ? json['contacts'] as List : const [];
    final parsedContacts = rawContacts
        .whereType<Map>()
        .map((e) => ExtractedCardContact.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final rawWarnings = json['warnings'] is List ? json['warnings'] as List : const [];
    final warnings = rawWarnings
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return CardExtractionResponse(
      success: json['success'] != false,
      extractionMethod: (json['extractionMethod'] ?? 'local_parser').toString(),
      model: json['model']?.toString(),
      quotaExceeded: json['quotaExceeded'] == true,
      contacts: parsedContacts,
      warnings: warnings,
    );
  }

  factory CardExtractionResponse.fromLocalParser(
    Map<String, dynamic> localData, {
    List<String> warnings = const [],
    bool quotaExceeded = false,
  }) {
    final phones = <String>[
      if ((localData['phone'] ?? '').toString().trim().isNotEmpty)
        localData['phone'].toString().trim(),
      if ((localData['alternativePhone'] ?? '').toString().trim().isNotEmpty)
        localData['alternativePhone'].toString().trim(),
    ];
    final emails = <String>[
      if ((localData['email'] ?? '').toString().trim().isNotEmpty)
        localData['email'].toString().trim().toLowerCase(),
    ];
    final servicesRaw = (localData['servicesOffered'] ?? '').toString().trim();
    final services = servicesRaw.isEmpty
        ? const <String>[]
        : servicesRaw
            .split(RegExp(r'[,;\n]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();

    final score = ((localData['confidenceScore'] ?? 50) as num).toDouble().clamp(0, 100) / 100.0;
    final personName = (localData['personName'] ?? '').toString().trim();
    final companyName = (localData['companyName'] ?? '').toString().trim();

    return CardExtractionResponse(
      success: true,
      extractionMethod: 'local_parser',
      model: null,
      quotaExceeded: quotaExceeded,
      warnings: warnings,
      contacts: [
        ExtractedCardContact(
          personName: personName.isEmpty ? null : personName,
          designation: (localData['designation'] ?? '').toString().trim().isEmpty
              ? null
              : localData['designation'].toString().trim(),
          companyName: companyName.isEmpty ? null : companyName,
          phoneNumbers: phones,
          emailAddresses: emails,
          website: (localData['website'] ?? '').toString().trim().isEmpty
              ? null
              : localData['website'].toString().trim(),
          address: (localData['address'] ?? '').toString().trim().isEmpty
              ? null
              : localData['address'].toString().trim(),
          city: (localData['city'] ?? '').toString().trim().isEmpty
              ? null
              : localData['city'].toString().trim(),
          state: (localData['state'] ?? '').toString().trim().isEmpty
              ? null
              : localData['state'].toString().trim(),
          country: (localData['country'] ?? 'India').toString().trim(),
          gstNumber: (localData['gstNumber'] ?? '').toString().trim().isEmpty
              ? null
              : localData['gstNumber'].toString().trim(),
          services: services,
          confidence: ExtractionConfidence(
            overall: score,
            personName: personName.isEmpty ? 0.0 : score,
            companyName: companyName.isEmpty ? 0.0 : score,
            phoneNumbers: phones.isEmpty ? 0.0 : 0.85,
            emailAddresses: emails.isEmpty ? 0.0 : 0.9,
          ),
        ),
      ],
    );
  }
}

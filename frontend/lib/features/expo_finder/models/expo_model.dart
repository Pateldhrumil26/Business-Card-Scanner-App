import 'package:intl/intl.dart';

/// Live event lifecycle status calculated automatically from event dates
/// in the event's own timezone.
enum ExpoLiveStatus { ongoing, upcoming, closed }

/// Registration availability, tracked independently from [ExpoLiveStatus].
enum ExpoRegistrationStatus { open, closed, soon, unknown }

/// Editorial/source verification state.
enum ExpoVerificationStatus { verified, pending, unverified }

class ExpoTimezoneHelper {
  /// Standard IANA timezone offsets (in minutes from UTC) for global business hubs.
  /// Supports both named IANA zones and explicit `UTC+HH:MM` / `+HH:MM` strings.
  static const Map<String, int> _baseOffsetsMinutes = {
    'UTC': 0,
    'Etc/UTC': 0,
    'Europe/London': 0,
    'Europe/Dublin': 0,
    'Europe/Berlin': 60,
    'Europe/Paris': 60,
    'Europe/Frankfurt': 60,
    'Europe/Amsterdam': 60,
    'Europe/Madrid': 60,
    'Europe/Rome': 60,
    'Europe/Zurich': 60,
    'Africa/Cairo': 120,
    'Africa/Johannesburg': 120,
    'Asia/Jerusalem': 120,
    'Europe/Istanbul': 180,
    'Asia/Riyadh': 180,
    'Asia/Dubai': 240,
    'Asia/Kolkata': 330,
    'Asia/Calcutta': 330,
    'Asia/Colombo': 330,
    'Asia/Dhaka': 360,
    'Asia/Bangkok': 420,
    'Asia/Jakarta': 420,
    'Asia/Singapore': 480,
    'Asia/Hong_Kong': 480,
    'Asia/Shanghai': 480,
    'Asia/Taipei': 480,
    'Asia/Seoul': 540,
    'Asia/Tokyo': 540,
    'Australia/Sydney': 600,
    'Australia/Melbourne': 600,
    'Pacific/Auckland': 720,
    'America/Sao_Paulo': -180,
    'America/New_York': -300,
    'America/Toronto': -300,
    'America/Chicago': -360,
    'America/Mexico_City': -360,
    'America/Denver': -420,
    'America/Los_Angeles': -480,
    'America/Vancouver': -480,
  };

  static const List<String> supportedTimezones = [
    'Asia/Kolkata',
    'Asia/Dubai',
    'Asia/Singapore',
    'Asia/Tokyo',
    'Asia/Shanghai',
    'Europe/Berlin',
    'Europe/London',
    'America/New_York',
    'America/Chicago',
    'America/Los_Angeles',
    'Australia/Sydney',
    'UTC',
  ];

  static int offsetMinutesFor(String tz, DateTime utcNow) {
    final trimmed = tz.trim();
    if (trimmed.isEmpty) return 330; // Default Asia/Kolkata

    // Explicit UTC+05:30 or -08:00 format
    final match = RegExp(r'^(?:UTC|GMT)?\s*([+-])(\d{1,2})(?::?(\d{2}))?$',
            caseSensitive: false)
        .firstMatch(trimmed);
    if (match != null) {
      final sign = match.group(1) == '-' ? -1 : 1;
      final hours = int.tryParse(match.group(2) ?? '0') ?? 0;
      final mins = int.tryParse(match.group(3) ?? '0') ?? 0;
      return sign * (hours * 60 + mins);
    }

    int base = _baseOffsetsMinutes[trimmed] ?? 0;
    if (!_baseOffsetsMinutes.containsKey(trimmed)) {
      return utcNow.toLocal().timeZoneOffset.inMinutes;
    }

    // Approximate Northern-Hemisphere DST (+60m Apr–Oct) for EU/US zones
    final isEuDstZone = trimmed.startsWith('Europe/');
    final isUsDstZone = trimmed == 'America/New_York' ||
        trimmed == 'America/Toronto' ||
        trimmed == 'America/Chicago' ||
        trimmed == 'America/Denver' ||
        trimmed == 'America/Los_Angeles' ||
        trimmed == 'America/Vancouver';

    if ((isEuDstZone || isUsDstZone) &&
        utcNow.month >= 4 &&
        utcNow.month <= 10) {
      base += 60;
    }
    return base;
  }

  /// Returns the current calendar date (midnight, date-only) in [timezone].
  static DateTime currentDateInTimezone(String timezone, {DateTime? nowUtc}) {
    final utc = (nowUtc ?? DateTime.now()).toUtc();
    final shifted = utc.add(Duration(minutes: offsetMinutesFor(timezone, utc)));
    return DateTime.utc(shifted.year, shifted.month, shifted.day);
  }
}

class ExpoModel {
  final String id;
  final String name;
  final String description;
  final String industry;
  final String bannerUrl;
  final DateTime startDate; // Date-only UTC (YYYY-MM-DD)
  final DateTime endDate; // Date-only UTC (YYYY-MM-DD)
  final String timezone;
  final String venueName;
  final String address;
  final String city;
  final String state;
  final String country;
  final double? latitude;
  final double? longitude;
  final String organiserName;
  final String organiserWebsite;
  final String organiserEmail;
  final String organiserPhone;
  final ExpoRegistrationStatus visitorRegistrationStatus;
  final String visitorRegistrationUrl;
  final ExpoRegistrationStatus exhibitorRegistrationStatus;
  final String exhibitorRegistrationUrl;
  final String entryFee;
  final String eligibility;
  final String exhibitorsInfo;
  final String officialWebsite;
  final String sourceUrl;
  final ExpoVerificationStatus verificationStatus;
  final bool isPublished;
  final bool isFeatured;
  final DateTime? lastVerifiedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ExpoModel({
    required this.id,
    required this.name,
    this.description = '',
    this.industry = 'General Business',
    this.bannerUrl = '',
    required this.startDate,
    required this.endDate,
    this.timezone = 'Asia/Kolkata',
    this.venueName = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.country = '',
    this.latitude,
    this.longitude,
    this.organiserName = '',
    this.organiserWebsite = '',
    this.organiserEmail = '',
    this.organiserPhone = '',
    this.visitorRegistrationStatus = ExpoRegistrationStatus.unknown,
    this.visitorRegistrationUrl = '',
    this.exhibitorRegistrationStatus = ExpoRegistrationStatus.unknown,
    this.exhibitorRegistrationUrl = '',
    this.entryFee = '',
    this.eligibility = '',
    this.exhibitorsInfo = '',
    this.officialWebsite = '',
    this.sourceUrl = '',
    this.verificationStatus = ExpoVerificationStatus.unverified,
    this.isPublished = true,
    this.isFeatured = false,
    this.lastVerifiedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Automatically calculates Ongoing / Upcoming / Closed in the event's timezone.
  ExpoLiveStatus computeLiveStatus({DateTime? nowUtc}) {
    final today =
        ExpoTimezoneHelper.currentDateInTimezone(timezone, nowUtc: nowUtc);
    final start = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final end = DateTime.utc(endDate.year, endDate.month, endDate.day);

    if (today.isBefore(start)) {
      return ExpoLiveStatus.upcoming;
    } else if (today.isAfter(end)) {
      return ExpoLiveStatus.closed;
    } else {
      return ExpoLiveStatus.ongoing;
    }
  }

  ExpoLiveStatus get liveStatus => computeLiveStatus();

  bool get isVerified => verificationStatus == ExpoVerificationStatus.verified;

  bool get hasCoordinates => latitude != null && longitude != null;

  String get formattedDateRange {
    final sameYear = startDate.year == endDate.year;
    final sameMonth = sameYear && startDate.month == endDate.month;
    final sameDay = sameMonth && startDate.day == endDate.day;

    if (sameDay) {
      return DateFormat('dd MMM yyyy').format(startDate);
    }
    if (sameMonth) {
      return '${DateFormat('dd').format(startDate)}–${DateFormat('dd MMM yyyy').format(endDate)}';
    }
    if (sameYear) {
      return '${DateFormat('dd MMM').format(startDate)} – ${DateFormat('dd MMM yyyy').format(endDate)}';
    }
    return '${DateFormat('dd MMM yyyy').format(startDate)} – ${DateFormat('dd MMM yyyy').format(endDate)}';
  }

  String get locationShort {
    final parts = [
      if (city.trim().isNotEmpty) city.trim(),
      if (country.trim().isNotEmpty) country.trim(),
    ];
    return parts.isEmpty ? 'Location unavailable' : parts.join(', ');
  }

  String get fullVenueAddress {
    final parts = [
      if (venueName.trim().isNotEmpty) venueName.trim(),
      if (address.trim().isNotEmpty) address.trim(),
      if (city.trim().isNotEmpty) city.trim(),
      if (state.trim().isNotEmpty && state.trim() != city.trim()) state.trim(),
      if (country.trim().isNotEmpty) country.trim(),
    ];
    return parts.isEmpty ? 'Information unavailable' : parts.join(', ');
  }

  static ExpoRegistrationStatus parseRegStatus(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'open':
        return ExpoRegistrationStatus.open;
      case 'closed':
        return ExpoRegistrationStatus.closed;
      case 'soon':
        return ExpoRegistrationStatus.soon;
      default:
        return ExpoRegistrationStatus.unknown;
    }
  }

  static String regStatusToDb(ExpoRegistrationStatus s) {
    switch (s) {
      case ExpoRegistrationStatus.open:
        return 'open';
      case ExpoRegistrationStatus.closed:
        return 'closed';
      case ExpoRegistrationStatus.soon:
        return 'soon';
      case ExpoRegistrationStatus.unknown:
        return 'unknown';
    }
  }

  static String regStatusLabel(ExpoRegistrationStatus s) {
    switch (s) {
      case ExpoRegistrationStatus.open:
        return 'Registration Open';
      case ExpoRegistrationStatus.closed:
        return 'Registration Closed';
      case ExpoRegistrationStatus.soon:
        return 'Opening Soon';
      case ExpoRegistrationStatus.unknown:
        return 'Status Unverified';
    }
  }

  static ExpoVerificationStatus parseVerification(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'verified':
        return ExpoVerificationStatus.verified;
      case 'pending':
        return ExpoVerificationStatus.pending;
      default:
        return ExpoVerificationStatus.unverified;
    }
  }

  static String verificationToDb(ExpoVerificationStatus s) {
    switch (s) {
      case ExpoVerificationStatus.verified:
        return 'verified';
      case ExpoVerificationStatus.pending:
        return 'pending';
      case ExpoVerificationStatus.unverified:
        return 'unverified';
    }
  }

  static DateTime _parseDateOnly(dynamic value) {
    final str = (value ?? '').toString().trim();
    if (str.length >= 10) {
      final parts = str.substring(0, 10).split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          return DateTime.utc(y, m, d);
        }
      }
    }
    final parsed = DateTime.tryParse(str) ?? DateTime.now().toUtc();
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  static String formatDateForDb(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  factory ExpoModel.fromJson(Map<String, dynamic> json) {
    final start = _parseDateOnly(json['start_date']);
    final end = _parseDateOnly(json['end_date']);
    return ExpoModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      industry: (json['industry'] ?? 'General Business').toString(),
      bannerUrl: (json['banner_url'] ?? '').toString(),
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      timezone: (json['timezone'] ?? 'Asia/Kolkata').toString(),
      venueName: (json['venue_name'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      latitude: (json['latitude'] is num)
          ? (json['latitude'] as num).toDouble()
          : double.tryParse((json['latitude'] ?? '').toString()),
      longitude: (json['longitude'] is num)
          ? (json['longitude'] as num).toDouble()
          : double.tryParse((json['longitude'] ?? '').toString()),
      organiserName: (json['organiser_name'] ?? '').toString(),
      organiserWebsite: (json['organiser_website'] ?? '').toString(),
      organiserEmail: (json['organiser_email'] ?? '').toString(),
      organiserPhone: (json['organiser_phone'] ?? '').toString(),
      visitorRegistrationStatus:
          parseRegStatus(json['visitor_registration_status']?.toString()),
      visitorRegistrationUrl:
          (json['visitor_registration_url'] ?? '').toString(),
      exhibitorRegistrationStatus:
          parseRegStatus(json['exhibitor_registration_status']?.toString()),
      exhibitorRegistrationUrl:
          (json['exhibitor_registration_url'] ?? '').toString(),
      entryFee: (json['entry_fee'] ?? '').toString(),
      eligibility: (json['eligibility'] ?? '').toString(),
      exhibitorsInfo: (json['exhibitors_info'] ?? '').toString(),
      officialWebsite: (json['official_website'] ?? '').toString(),
      sourceUrl: (json['source_url'] ?? '').toString(),
      verificationStatus:
          parseVerification(json['verification_status']?.toString()),
      isPublished: json['is_published'] == null
          ? true
          : (json['is_published'] == true),
      isFeatured: json['is_featured'] == true,
      lastVerifiedAt: json['last_verified_at'] != null
          ? DateTime.tryParse(json['last_verified_at'].toString())
          : null,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toUpsertPayload() {
    return {
      'name': name.trim(),
      'description': description.trim(),
      'industry': industry.trim().isEmpty ? 'General Business' : industry.trim(),
      'banner_url': bannerUrl.trim(),
      'start_date': formatDateForDb(startDate),
      'end_date': formatDateForDb(endDate.isBefore(startDate) ? startDate : endDate),
      'timezone': timezone.trim().isEmpty ? 'Asia/Kolkata' : timezone.trim(),
      'venue_name': venueName.trim(),
      'address': address.trim(),
      'city': city.trim(),
      'state': state.trim(),
      'country': country.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'organiser_name': organiserName.trim(),
      'organiser_website': organiserWebsite.trim(),
      'organiser_email': organiserEmail.trim(),
      'organiser_phone': organiserPhone.trim(),
      'visitor_registration_status': regStatusToDb(visitorRegistrationStatus),
      'visitor_registration_url': visitorRegistrationUrl.trim(),
      'exhibitor_registration_status':
          regStatusToDb(exhibitorRegistrationStatus),
      'exhibitor_registration_url': exhibitorRegistrationUrl.trim(),
      'entry_fee': entryFee.trim(),
      'eligibility': eligibility.trim(),
      'exhibitors_info': exhibitorsInfo.trim(),
      'official_website': officialWebsite.trim(),
      'source_url': sourceUrl.trim(),
      'verification_status': verificationToDb(verificationStatus),
      'is_published': isPublished,
      'is_featured': isFeatured,
      if (lastVerifiedAt != null)
        'last_verified_at': lastVerifiedAt!.toUtc().toIso8601String(),
    };
  }
}

class SavedExpoModel {
  final String id;
  final String userId;
  final String expoId;
  final bool reminderEnabled;
  final bool attended;
  final DateTime createdAt;

  const SavedExpoModel({
    required this.id,
    required this.userId,
    required this.expoId,
    this.reminderEnabled = false,
    this.attended = false,
    required this.createdAt,
  });

  factory SavedExpoModel.fromJson(Map<String, dynamic> json) {
    return SavedExpoModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      expoId: (json['expo_id'] ?? '').toString(),
      reminderEnabled: json['reminder_enabled'] == true,
      attended: json['attended'] == true,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class AdminExpoStats {
  final int totalExpos;
  final int publishedExpos;
  final int verifiedExpos;
  final int totalSaves;
  final int totalReminders;
  final Map<String, int> saveCountsByExpo;

  const AdminExpoStats({
    this.totalExpos = 0,
    this.publishedExpos = 0,
    this.verifiedExpos = 0,
    this.totalSaves = 0,
    this.totalReminders = 0,
    this.saveCountsByExpo = const {},
  });

  factory AdminExpoStats.fromJson(Map<String, dynamic> json) {
    final rawMap = json['save_counts_by_expo'];
    final counts = <String, int>{};
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        counts[k.toString()] = (v is num) ? v.toInt() : 0;
      });
    }
    return AdminExpoStats(
      totalExpos: (json['total_expos'] is num)
          ? (json['total_expos'] as num).toInt()
          : 0,
      publishedExpos: (json['published_expos'] is num)
          ? (json['published_expos'] as num).toInt()
          : 0,
      verifiedExpos: (json['verified_expos'] is num)
          ? (json['verified_expos'] as num).toInt()
          : 0,
      totalSaves: (json['total_saves'] is num)
          ? (json['total_saves'] as num).toInt()
          : 0,
      totalReminders: (json['total_reminders'] is num)
          ? (json['total_reminders'] as num).toInt()
          : 0,
      saveCountsByExpo: counts,
    );
  }
}

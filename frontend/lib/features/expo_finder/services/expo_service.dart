import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';

class ExpoService {
  static SupabaseClient get _supabase => SupabaseConfig.client;

  /// Validates external URLs strictly (http/https with valid host) before opening or saving.
  static bool isValidExternalUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    final isHttp = uri.scheme == 'http' || uri.scheme == 'https';
    return isHttp && uri.host.isNotEmpty && uri.host.contains('.');
  }

  static String normalizeExternalUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  /// Known official banner images scraped from official Indian expo websites,
  /// used automatically when an existing database row has an empty `banner_url`.
  static const Map<String, String> _verifiedOfficialBannersByDomain = {
    'engiexpo.com':
        'https://engiexpo.com/Upload/Exhibition_BannerImage/2026/19_022107.jpg',
    'sitex.sgcci.in':
        'https://sitex.sgcci.in/wp-content/uploads/2025/08/SIECC-main-banner.webp',
    'sgcci.in':
        'https://sitex.sgcci.in/wp-content/uploads/2025/08/SIECC-main-banner.webp',
    'imtex.in': 'https://www.imtma.in/images/popup.webp',
    'imtma.in': 'https://www.imtma.in/images/popup.webp',
    'plastivision.org':
        'https://www.plastivision.org/assets/img/stats-bg-1.webp',
    'elecrama.com':
        'https://elecrama.com/wp-content/uploads/2026/10/Web-Banner-with-Details-1920x580-2610.png',
    'indiatradefair.com':
        'https://www.itpo.gov.in/assets/images/video-thumbnail.webp',
    'itpo.gov.in':
        'https://www.itpo.gov.in/assets/images/video-thumbnail.webp',
    'cphi.com':
        'https://knect365.imgix.net/uploads/hero-india-image-2025-3bc368b00c3a435c72abeab768dc8197-3bc368b00c3a435c72abeab768dc8197.webp?auto=format&fit=max&w=1200',
    'himtex.in':
        'https://himtex.in/assets/images/background/himtex-home.jpg',
  };

  /// Resolves the best official banner image for an expo and ensures it is
  /// CORS-safe for Flutter Web CanvasKit (`wsrv.nl` global image proxy for external domains,
  /// direct URL for Supabase Storage uploads).
  static String resolveBannerUrl(ExpoModel expo, {bool onWeb = false}) {
    var url = expo.bannerUrl.trim();

    if (url.isEmpty) {
      for (final candidate in [
        expo.officialWebsite,
        expo.sourceUrl,
        expo.organiserWebsite,
      ]) {
        final norm = normalizeExternalUrl(candidate);
        final host = Uri.tryParse(norm)?.host.toLowerCase() ?? '';
        if (host.isEmpty) continue;
        for (final entry in _verifiedOfficialBannersByDomain.entries) {
          if (host == entry.key || host.endsWith('.${entry.key}')) {
            url = entry.value;
            break;
          }
        }
        if (url.isNotEmpty) break;
      }
    }

    if (url.isEmpty || !isValidExternalUrl(url)) return '';

    // Supabase Storage buckets and wsrv.nl already send `Access-Control-Allow-Origin: *`
    if (!onWeb ||
        url.contains('.supabase.co/') ||
        url.contains('wsrv.nl/')) {
      return url;
    }

    return 'https://wsrv.nl/?url=${Uri.encodeComponent(url)}&w=960&h=480&fit=cover&output=jpg';
  }

  /// Resolves a 1:1 square-converted thumbnail URL for compact square ExpoCard slots.
  static String resolveSquareThumbUrl(ExpoModel expo, {int size = 320}) {
    var url = expo.bannerUrl.trim();
    if (url.isEmpty) {
      url = resolveBannerUrl(expo, onWeb: false);
    }
    if (url.isEmpty || !isValidExternalUrl(url)) return '';
    if (url.contains('.supabase.co/') || url.contains('wsrv.nl/')) {
      return url;
    }
    return 'https://wsrv.nl/?url=${Uri.encodeComponent(url)}&w=$size&h=$size&fit=cover&a=attention&output=jpg';
  }

  /// Builds a Google Maps search/navigation URL from coordinates or full venue address.
  static String buildGoogleMapsUrl(ExpoModel expo) {
    if (expo.hasCoordinates) {
      final query = Uri.encodeComponent(
        expo.venueName.trim().isNotEmpty
            ? '${expo.venueName.trim()}, ${expo.city.trim()}'
            : '${expo.latitude},${expo.longitude}',
      );
      return 'https://www.google.com/maps/search/?api=1&query=$query';
    }
    final q = Uri.encodeComponent(expo.fullVenueAddress);
    return 'https://www.google.com/maps/search/?api=1&query=$q';
  }

  /// Builds a universal Google Calendar event creation URL (works on Android, iOS & Web).
  static String buildGoogleCalendarUrl(ExpoModel expo) {
    String fmtCalDate(DateTime d) {
      final y = d.year.toString().padLeft(4, '0');
      final m = d.month.toString().padLeft(2, '0');
      final day = d.day.toString().padLeft(2, '0');
      return '$y$m$day';
    }

    final startStr = fmtCalDate(expo.startDate);
    // All-day Google Calendar end dates are exclusive (+1 day)
    final exclusiveEnd = expo.endDate.add(const Duration(days: 1));
    final endStr = fmtCalDate(exclusiveEnd);

    final detailsBuffer = StringBuffer();
    if (expo.description.trim().isNotEmpty) {
      detailsBuffer.writeln(expo.description.trim());
    }
    if (expo.officialWebsite.trim().isNotEmpty) {
      detailsBuffer.writeln('\nOfficial Website: ${expo.officialWebsite.trim()}');
    }

    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': expo.name,
      'dates': '$startStr/$endStr',
      'details': detailsBuffer.toString().trim(),
      'location': expo.fullVenueAddress,
      'ctz': expo.timezone,
    });
    return uri.toString();
  }

  /// Fetches distinct (city, state) pairs of all published India expos for filter dropdowns.
  static Future<List<({String city, String state})>> fetchStateCityCatalog() async {
    try {
      final rows = await _supabase
          .from('expos')
          .select('city, state')
          .eq('is_published', true)
          .ilike('country', 'India');
      return (rows as List)
          .map((r) => (
                city: (r['city'] ?? '').toString().trim(),
                state: (r['state'] ?? '').toString().trim(),
              ))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Fetches paginated expos from Supabase with optional search, industry, country & date filters.
  static Future<List<ExpoModel>> fetchExpos({
    int page = 1,
    int pageSize = 20,
    String search = '',
    String industry = '',
    String country = '',
    DateTime? fromDate,
    DateTime? toDate,
    bool includeUnpublished = false,
  }) async {
    var query = _supabase.from('expos').select().ilike('country', 'India');

    if (!includeUnpublished) {
      query = query.eq('is_published', true);
    }

    if (industry.trim().isNotEmpty && industry != 'All Industries') {
      query = query.eq('industry', industry.trim());
    }

    if (country.trim().isNotEmpty && country != 'All Cities / States') {
      final loc = country.trim().replaceAll(',', ' ');
      const abbrByFull = <String, List<String>>{
        'andhra pradesh': ['AP'],
        'assam': ['AS'],
        'bihar': ['BR'],
        'chandigarh': ['CH'],
        'delhi': ['DL', 'New Delhi', 'Delhi NCR'],
        'goa': ['GA'],
        'gujarat': ['GJ'],
        'haryana': ['HR'],
        'himachal pradesh': ['HP'],
        'jharkhand': ['JH'],
        'karnataka': ['KA'],
        'kerala': ['KL'],
        'madhya pradesh': ['MP'],
        'maharashtra': ['MH'],
        'odisha': ['OD', 'OR'],
        'punjab': ['PB'],
        'rajasthan': ['RJ'],
        'tamil nadu': ['TN'],
        'telangana': ['TS', 'TG'],
        'uttar pradesh': ['UP'],
        'uttarakhand': ['UK', 'UT'],
        'west bengal': ['WB'],
      };
      final orParts = <String>[
        'city.ilike.%$loc%',
        'state.ilike.%$loc%',
        'venue_name.ilike.%$loc%',
      ];
      final aliases = abbrByFull[loc.toLowerCase()];
      if (aliases != null) {
        for (final a in aliases) {
          orParts.add('state.ilike.$a');
        }
      }
      query = query.or(orParts.join(','));
    }

    if (fromDate != null) {
      query = query.gte('end_date', ExpoModel.formatDateForDb(fromDate));
    }

    if (toDate != null) {
      query = query.lte('start_date', ExpoModel.formatDateForDb(toDate));
    }

    final q = search.trim();
    if (q.isNotEmpty) {
      final safe = q.replaceAll(',', ' ');
      query = query.or(
        'name.ilike.%$safe%,city.ilike.%$safe%,country.ilike.%$safe%,industry.ilike.%$safe%,organiser_name.ilike.%$safe%,venue_name.ilike.%$safe%',
      );
    }

    final from = (page - 1) * pageSize;
    final to = from + pageSize - 1;

    final rows = await query
        .order('is_featured', ascending: false)
        .order('start_date', ascending: true)
        .range(from, to);

    return (rows as List)
        .map((r) => ExpoModel.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  /// Fetches the current authenticated user's saved_expos records.
  static Future<List<SavedExpoModel>> fetchMySavedExpos() async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return [];

    final rows = await _supabase
        .from('saved_expos')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => SavedExpoModel.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  static Future<SavedExpoModel> saveExpo({
    required String expoId,
    bool reminderEnabled = false,
    bool attended = false,
  }) async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('Please sign in to save expos.');
    }

    final row = await _supabase
        .from('saved_expos')
        .upsert(
          {
            'user_id': uid,
            'expo_id': expoId,
            'reminder_enabled': reminderEnabled,
            'attended': attended,
          },
          onConflict: 'user_id,expo_id',
        )
        .select()
        .single();

    return SavedExpoModel.fromJson(Map<String, dynamic>.from(row));
  }

  static Future<void> unsaveExpo(String expoId) async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return;

    await _supabase
        .from('saved_expos')
        .delete()
        .eq('user_id', uid)
        .eq('expo_id', expoId);
  }

  // ============================================================================
  // ADMIN OPERATIONS (Protected by Supabase RLS `public.is_admin()`)
  // ============================================================================

  static Future<AdminExpoStats> fetchAdminExpoStats() async {
    final res = await _supabase.rpc('get_admin_expo_stats');
    if (res is Map) {
      return AdminExpoStats.fromJson(Map<String, dynamic>.from(res));
    }
    return const AdminExpoStats();
  }

  static Future<String> uploadExpoBanner({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    final contentType = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    final path =
        'banners/${DateTime.now().millisecondsSinceEpoch}_${fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';

    await _supabase.storage.from('expo-banners').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    return _supabase.storage.from('expo-banners').getPublicUrl(path);
  }

  static Future<ExpoModel> createExpo(ExpoModel draft) async {
    // Prevent duplicate event before insert
    final existing = await _supabase
        .from('expos')
        .select('id')
        .ilike('name', draft.name.trim())
        .eq('start_date', ExpoModel.formatDateForDb(draft.startDate))
        .ilike('city', draft.city.trim())
        .maybeSingle();

    if (existing != null) {
      throw Exception(
        'Duplicate prevented: "${draft.name.trim()}" in ${draft.city.trim()} on ${ExpoModel.formatDateForDb(draft.startDate)} already exists.',
      );
    }

    final payload = draft.toUpsertPayload();
    final uid = _supabase.auth.currentUser?.id;
    if (uid != null) {
      payload['created_by'] = uid;
    }

    final row = await _supabase.from('expos').insert(payload).select().single();
    return ExpoModel.fromJson(Map<String, dynamic>.from(row));
  }

  static Future<ExpoModel> updateExpo(String id, ExpoModel updated) async {
    final row = await _supabase
        .from('expos')
        .update(updated.toUpsertPayload())
        .eq('id', id)
        .select()
        .single();
    return ExpoModel.fromJson(Map<String, dynamic>.from(row));
  }

  static Future<void> setExpoPublished(String id, bool published) async {
    await _supabase
        .from('expos')
        .update({'is_published': published})
        .eq('id', id);
  }

  static Future<ExpoModel> markExpoVerified(String id) async {
    final row = await _supabase
        .from('expos')
        .update({
          'verification_status': 'verified',
          'last_verified_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .select()
        .single();
    return ExpoModel.fromJson(Map<String, dynamic>.from(row));
  }

  static Future<void> deleteExpo(String id) async {
    await _supabase.from('expos').delete().eq('id', id);
  }

  /// Calls the `sync-expos` Edge Function to fetch verified schema.org/Event metadata
  /// from an official event website URL without fabricating missing fields.
  static Future<Map<String, dynamic>?> verifyAndExtractFromUrl(String url) async {
    final normalized = normalizeExternalUrl(url);
    if (!isValidExternalUrl(normalized)) {
      throw Exception('Please enter a valid https:// official website URL.');
    }
    final res = await _supabase.functions.invoke(
      'sync-expos',
      body: {'url': normalized},
    );
    if (res.status != 200) {
      final err = (res.data is Map) ? res.data['error'] : null;
      throw Exception(err ?? 'Unable to verify event URL (HTTP ${res.status}).');
    }
    if (res.data is Map) {
      return Map<String, dynamic>.from(res.data as Map);
    }
    return null;
  }

  /// Calls the `sync-expos` Edge Function in `auto_sync_india` mode to automatically
  /// fetch newly announced India business expos from official event feeds.
  ///
  /// When `force == false`, the server enforces a 12-hour cooldown so regular
  /// user refreshes only fetch fresh market events when stale.
  static Future<Map<String, dynamic>> autoSyncLiveIndiaExpos({
    bool force = false,
  }) async {
    final res = await _supabase.functions.invoke(
      'sync-expos',
      body: {'action': 'auto_sync_india', 'force': force},
    );
    if (res.status != 200) {
      final err = (res.data is Map) ? res.data['error'] : null;
      throw Exception(err ?? 'Live expo sync failed (HTTP ${res.status}).');
    }
    if (res.data is Map) {
      return Map<String, dynamic>.from(res.data as Map);
    }
    return const {'synced': 0, 'skipped': true};
  }

  /// Subscribes to Supabase Realtime changes on `public.expos` so newly discovered
  /// or updated India expos appear automatically without app restart.
  static RealtimeChannel subscribeToExpoUpdates(void Function() onChanged) {
    return _supabase
        .channel('public:expos-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'expos',
          callback: (_) => onChanged(),
        )
        .subscribe();
  }

  static Future<void> unsubscribeExpoUpdates(RealtimeChannel channel) async {
    await _supabase.removeChannel(channel);
  }
}

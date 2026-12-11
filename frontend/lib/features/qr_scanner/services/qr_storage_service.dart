import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';
import 'package:frontend/features/qr_scanner/models/qr_scan_model.dart';

class QrStorageService {
  static final _supabase = SupabaseConfig.client;

  static Future<QrScanModel> saveScan({
    required String rawValue,
    required String barcodeFormat,
    required QrExtractionModel extraction,
    String? linkedContactId,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('You must be logged in to save scans.');
    }

    final inserted = await _supabase
        .from('qr_scans')
        .insert({
          'user_id': userId,
          'category': extraction.category,
          'title': extraction.title,
          'subtitle': extraction.subtitle,
          'raw_value': rawValue,
          'barcode_format': barcodeFormat,
          'parsed_data': extraction.toJson(),
          if (linkedContactId != null) 'linked_contact_id': linkedContactId,
        })
        .select()
        .single();

    return QrScanModel.fromJson(inserted);
  }

  static Future<List<QrScanModel>> fetchHistory({
    int page = 1,
    int pageSize = 20,
    String? category,
    String? searchQuery,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final from = (page - 1) * pageSize;
    final to = from + pageSize - 1;

    var query = _supabase
        .from('qr_scans')
        .select()
        .eq('user_id', userId);

    if (category != null && category.isNotEmpty && category != 'all') {
      query = query.eq('category', category);
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim();
      query = query.or('title.ilike.%$q%,subtitle.ilike.%$q%,raw_value.ilike.%$q%');
    }

    final rows = await query
        .order('created_at', ascending: false)
        .range(from, to);

    return (rows as List)
        .map((e) => QrScanModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> deleteScan(String id) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase
        .from('qr_scans')
        .delete()
        .eq('id', id)
        .eq('user_id', userId);
  }

  static Future<void> clearAllHistory() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('qr_scans').delete().eq('user_id', userId);
  }
}

import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/qr_scanner/models/qr_share_model.dart';

class QrShareService {
  static final _supabase = SupabaseConfig.client;

  static Future<QrShareModel> createShareLink({
    required String category,
    required String title,
    required Map<String, dynamic> sharedData,
    required String linkType, // 'public' | 'one_time'
    required String expiryOption, // '1h' | '24h' | '7d' | '30d' | 'never'
  }) async {
    final res = await _supabase.functions.invoke(
      'create-qr-share',
      body: {
        'category': category,
        'title': title,
        'sharedData': sharedData,
        'linkType': linkType,
        'expiryOption': expiryOption,
      },
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true) {
      return QrShareModel.fromJson({
        ...Map<String, dynamic>.from(data),
        'category': category,
        'title': title,
        'shared_data': sharedData,
      });
    }

    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'Failed to create share link.';
    throw Exception(msg);
  }

  static Future<List<QrShareModel>> listShareLinks({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _supabase.functions.invoke(
      'list-qr-shares',
      body: {'page': page, 'pageSize': pageSize},
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true &&
        data['items'] is List) {
      return (data['items'] as List)
          .whereType<Map>()
          .map((e) => QrShareModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  static Future<void> revokeShareLink(String shareId) async {
    final res = await _supabase.functions.invoke(
      'revoke-qr-share',
      body: {'shareId': shareId},
    );
    final data = res.data;
    if (res.status < 200 ||
        res.status >= 300 ||
        data is! Map ||
        data['success'] != true) {
      final msg = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'Failed to revoke share link.';
      throw Exception(msg);
    }
  }
}

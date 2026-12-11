import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';

class QrAiService {
  static Future<QrExtractionModel> extractWithGemini({
    required String rawValue,
    String barcodeFormat = 'QR_CODE',
  }) async {
    final res = await SupabaseConfig.client.functions.invoke(
      'extract-qr',
      body: {
        'raw_value': rawValue,
        'barcode_format': barcodeFormat,
      },
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true &&
        data['extraction'] is Map) {
      return QrExtractionModel.fromJson(
        Map<String, dynamic>.from(data['extraction'] as Map),
        usedAi: true,
      );
    }

    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'AI extraction failed.';
    throw Exception(msg);
  }
}

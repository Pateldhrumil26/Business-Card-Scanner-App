import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';

class UploadedCardResult {
  final String cardId;
  final String imageUrl;
  final String? backImageUrl;

  UploadedCardResult({
    required this.cardId,
    required this.imageUrl,
    this.backImageUrl,
  });
}

class SupabaseStorageService {
  static SupabaseClient get _client => SupabaseConfig.client;

  /// Uploads a front (and optional back) business card image to Supabase Storage
  /// and inserts a record in `business_cards` table.
  static Future<UploadedCardResult?> uploadBusinessCard({
    required File frontFile,
    File? backFile,
    String extractedText = '',
    String? extractionMethod,
    String? extractionModel,
    double? extractionConfidence,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to upload cards.');
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final frontExt = frontFile.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
    final frontStoragePath = '${user.id}/card_${timestamp}_front.$frontExt';

    await _client.storage.from(SupabaseConfig.cardImagesBucket).upload(
          frontStoragePath,
          frontFile,
          fileOptions: FileOptions(
            contentType: frontExt == 'png' ? 'image/png' : 'image/jpeg',
            upsert: true,
          ),
        );

    final frontUrl = _client.storage
        .from(SupabaseConfig.cardImagesBucket)
        .getPublicUrl(frontStoragePath);

    String backUrl = '';
    String backStoragePath = '';
    if (backFile != null && await backFile.exists()) {
      final backExt = backFile.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      backStoragePath = '${user.id}/card_${timestamp}_back.$backExt';

      await _client.storage.from(SupabaseConfig.cardImagesBucket).upload(
            backStoragePath,
            backFile,
            fileOptions: FileOptions(
              contentType: backExt == 'png' ? 'image/png' : 'image/jpeg',
              upsert: true,
            ),
          );

      backUrl = _client.storage
          .from(SupabaseConfig.cardImagesBucket)
          .getPublicUrl(backStoragePath);
    }

    // Insert row into `business_cards` (falls back if optional 004 metadata columns are not yet migrated)
    final basePayload = <String, dynamic>{
      'user_id': user.id,
      'original_image': frontUrl,
      'back_image': backUrl,
      'storage_path': frontStoragePath,
      'back_storage_path': backStoragePath,
      'extracted_text': extractedText,
      'processing_status': 'completed',
    };
    final fullPayload = <String, dynamic>{
      ...basePayload,
      if (extractionMethod != null && extractionMethod.isNotEmpty)
        'extraction_method': extractionMethod,
      if (extractionModel != null && extractionModel.isNotEmpty)
        'extraction_model': extractionModel,
      if (extractionConfidence != null)
        'extraction_confidence': extractionConfidence,
    };

    Map<String, dynamic> inserted;
    try {
      inserted = await _client
          .from('business_cards')
          .insert(fullPayload)
          .select('id, original_image, back_image')
          .single();
    } on PostgrestException {
      inserted = await _client
          .from('business_cards')
          .insert(basePayload)
          .select('id, original_image, back_image')
          .single();
    }

    return UploadedCardResult(
      cardId: inserted['id'].toString(),
      imageUrl: inserted['original_image'] ?? frontUrl,
      backImageUrl: (inserted['back_image'] as String?)?.isNotEmpty == true
          ? inserted['back_image']
          : null,
    );
  }
}

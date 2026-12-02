import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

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

    // Insert row into `business_cards`
    final inserted = await _client
        .from('business_cards')
        .insert({
          'user_id': user.id,
          'original_image': frontUrl,
          'back_image': backUrl,
          'storage_path': frontStoragePath,
          'back_storage_path': backStoragePath,
          'extracted_text': extractedText,
          'processing_status': 'completed',
        })
        .select('id, original_image, back_image')
        .single();

    return UploadedCardResult(
      cardId: inserted['id'].toString(),
      imageUrl: inserted['original_image'] ?? frontUrl,
      backImageUrl: (inserted['back_image'] as String?)?.isNotEmpty == true
          ? inserted['back_image']
          : null,
    );
  }
}

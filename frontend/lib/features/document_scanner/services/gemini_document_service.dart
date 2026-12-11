import 'dart:convert';
import 'dart:typed_data';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/document_scanner/models/ai_document_result.dart';

class GeminiDocumentService {
  static final _supabase = SupabaseConfig.client;

  static Future<AiDocumentResult> analyzeDocument({
    required String extractedText,
    Uint8List? firstPageBytes,
  }) async {
    final res = await _supabase.functions.invoke(
      'extract-document',
      body: {
        'action': 'extract',
        'extractedText': extractedText,
        if (firstPageBytes != null && firstPageBytes.isNotEmpty)
          'imageBase64': base64Encode(firstPageBytes),
        if (firstPageBytes != null && firstPageBytes.isNotEmpty)
          'imageMimeType': 'image/jpeg',
      },
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true) {
      return AiDocumentResult.fromJson(Map<String, dynamic>.from(data));
    }

    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'AI document analysis failed.';
    throw Exception(msg);
  }

  static Future<String> askDocument({
    required String question,
    required String extractedText,
    Map<String, dynamic>? aiExtractedData,
  }) async {
    final res = await _supabase.functions.invoke(
      'extract-document',
      body: {
        'action': 'ask',
        'question': question,
        'extractedText': extractedText,
        'aiExtractedData': aiExtractedData ?? {},
      },
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true) {
      return (data['answer'] ?? '').toString();
    }

    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'Failed to get answer.';
    throw Exception(msg);
  }

  static Future<String> translateDocument({
    required String extractedText,
    required String targetLanguage,
  }) async {
    final res = await _supabase.functions.invoke(
      'extract-document',
      body: {
        'action': 'translate',
        'extractedText': extractedText,
        'targetLanguage': targetLanguage,
      },
    );

    final data = res.data;
    if (res.status >= 200 &&
        res.status < 300 &&
        data is Map &&
        data['success'] == true) {
      return (data['translatedText'] ?? '').toString();
    }

    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'Translation failed.';
    throw Exception(msg);
  }
}

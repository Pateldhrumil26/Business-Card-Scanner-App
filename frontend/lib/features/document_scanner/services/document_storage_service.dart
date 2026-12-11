import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/document_scanner/models/ai_document_result.dart';
import 'package:frontend/features/document_scanner/models/document_model.dart';

class DocumentStorageService {
  static final _supabase = SupabaseConfig.client;

  static Future<DocumentModel> saveDocument({
    required String documentName,
    required AiDocumentResult aiResult,
    required String extractedText,
    required List<Uint8List> pageImages,
    Uint8List? pdfBytes,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated.');

    final docId = DateTime.now().millisecondsSinceEpoch.toString();
    final uploadedPaths = <String>[];
    int totalSize = 0;

    for (var i = 0; i < pageImages.length; i++) {
      final bytes = pageImages[i];
      totalSize += bytes.length;
      final path = 'users/$userId/documents/$docId/original/page_${i + 1}.jpg';
      await _supabase.storage.from('scanned-documents').uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
          );
      uploadedPaths.add(path);
    }

    String pdfPath = '';
    if (pdfBytes != null && pdfBytes.isNotEmpty) {
      totalSize += pdfBytes.length;
      pdfPath = 'users/$userId/documents/$docId/pdf/document.pdf';
      await _supabase.storage.from('scanned-documents').uploadBinary(
            pdfPath,
            pdfBytes,
            fileOptions: const FileOptions(upsert: true, contentType: 'application/pdf'),
          );
    }

    final inserted = await _supabase
        .from('scanned_documents')
        .insert({
          'user_id': userId,
          'document_name': documentName.trim(),
          'document_type': aiResult.documentType,
          'category': aiResult.displayCategory,
          'original_file_paths': uploadedPaths,
          'pdf_storage_path': pdfPath,
          'extracted_text': extractedText,
          'ai_extracted_data': aiResult.toJson(),
          'summary': aiResult.summary,
          'page_count': pageImages.length,
          'file_size': totalSize,
        })
        .select()
        .single();

    return DocumentModel.fromJson(inserted);
  }

  static Future<List<DocumentModel>> fetchDocuments({
    String? category,
    String? searchQuery,
    String sortBy = 'newest',
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    var query = _supabase
        .from('scanned_documents')
        .select()
        .eq('user_id', userId);

    if (category != null && category.isNotEmpty && category != 'All Documents') {
      query = query.eq('category', category);
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim();
      query = query.or('document_name.ilike.%$q%,extracted_text.ilike.%$q%,summary.ilike.%$q%');
    }

    final ascending = sortBy == 'oldest' || sortBy == 'name';
    final orderCol = sortBy == 'name' ? 'document_name' : 'created_at';
    final rows = await query.order(orderCol, ascending: ascending).limit(50);

    return (rows as List)
        .map((e) => DocumentModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<Uint8List> downloadPdfBytes(String storagePath) async {
    return await _supabase.storage
        .from('scanned-documents')
        .download(storagePath);
  }

  static Future<void> deleteDocument(DocumentModel doc) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    final toRemove = <String>[
      ...doc.originalFilePaths,
      if (doc.pdfStoragePath.isNotEmpty) doc.pdfStoragePath,
    ];
    if (toRemove.isNotEmpty) {
      try {
        await _supabase.storage.from('scanned-documents').remove(toRemove);
      } catch (_) {}
    }

    await _supabase
        .from('scanned_documents')
        .delete()
        .eq('id', doc.id)
        .eq('user_id', userId);
  }
}

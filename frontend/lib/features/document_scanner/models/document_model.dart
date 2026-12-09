class DocumentModel {
  final String id;
  final String userId;
  final String documentName;
  final String documentType;
  final String category;
  final String folderName;
  final List<String> originalFilePaths;
  final String pdfStoragePath;
  final String extractedText;
  final Map<String, dynamic> aiExtractedData;
  final String summary;
  final int pageCount;
  final int fileSize;
  final DateTime createdAt;

  const DocumentModel({
    required this.id,
    required this.userId,
    required this.documentName,
    required this.documentType,
    required this.category,
    this.folderName = '',
    this.originalFilePaths = const [],
    this.pdfStoragePath = '',
    this.extractedText = '',
    this.aiExtractedData = const {},
    this.summary = '',
    this.pageCount = 1,
    this.fileSize = 0,
    required this.createdAt,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    final rawPaths = json['original_file_paths'];
    final rawAi = json['ai_extracted_data'];
    return DocumentModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      documentName: (json['document_name'] ?? 'Untitled Document').toString(),
      documentType: (json['document_type'] ?? 'general').toString(),
      category: (json['category'] ?? 'Other Documents').toString(),
      folderName: (json['folder_name'] ?? '').toString(),
      originalFilePaths: rawPaths is List
          ? rawPaths.map((e) => e.toString()).toList()
          : const [],
      pdfStoragePath: (json['pdf_storage_path'] ?? '').toString(),
      extractedText: (json['extracted_text'] ?? '').toString(),
      aiExtractedData: rawAi is Map
          ? Map<String, dynamic>.from(rawAi)
          : const {},
      summary: (json['summary'] ?? '').toString(),
      pageCount: (json['page_count'] is num) ? (json['page_count'] as num).toInt() : 1,
      fileSize: (json['file_size'] is num) ? (json['file_size'] as num).toInt() : 0,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

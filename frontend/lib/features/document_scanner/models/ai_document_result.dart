class AiDocumentResult {
  final String documentType;
  final double confidence;
  final String documentTitle;
  final String summary;
  final String cleanedText;
  final Map<String, dynamic>? invoice;
  final List<String> importantDates;
  final List<String> keywords;
  final List<String> keyPoints;
  final String extractedText;

  const AiDocumentResult({
    required this.documentType,
    this.confidence = 0.85,
    required this.documentTitle,
    this.summary = '',
    this.cleanedText = '',
    this.invoice,
    this.importantDates = const [],
    this.keywords = const [],
    this.keyPoints = const [],
    this.extractedText = '',
  });

  String get displayCategory {
    switch (documentType.toLowerCase()) {
      case 'invoice':
      case 'purchase_invoice':
      case 'sales_invoice':
      case 'tax_invoice':
      case 'credit_note':
      case 'debit_note':
        return 'Invoices';
      case 'receipt':
      case 'payment_receipt':
        return 'Receipts';
      case 'letter':
        return 'Letters';
      case 'agreement':
        return 'Agreements';
      case 'certificate':
        return 'Certificates';
      case 'notes':
        return 'Notes';
      default:
        return 'Other Documents';
    }
  }

  factory AiDocumentResult.fromJson(Map<String, dynamic> json) {
    return AiDocumentResult(
      documentType: (json['documentType'] ?? 'general').toString(),
      confidence: (json['confidence'] is num)
          ? (json['confidence'] as num).toDouble()
          : 0.8,
      documentTitle: (json['documentTitle'] ?? 'Scanned Document').toString(),
      summary: (json['summary'] ?? '').toString(),
      cleanedText: (json['cleanedText'] ?? json['extractedText'] ?? '').toString(),
      invoice: json['invoice'] is Map
          ? Map<String, dynamic>.from(json['invoice'] as Map)
          : null,
      importantDates: (json['importantDates'] is List)
          ? (json['importantDates'] as List).map((e) => e.toString()).toList()
          : [],
      keywords: (json['keywords'] is List)
          ? (json['keywords'] as List).map((e) => e.toString()).toList()
          : [],
      keyPoints: (json['keyPoints'] is List)
          ? (json['keyPoints'] as List).map((e) => e.toString()).toList()
          : [],
      extractedText: (json['extractedText'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'documentType': documentType,
        'confidence': confidence,
        'documentTitle': documentTitle,
        'summary': summary,
        'cleanedText': cleanedText,
        if (invoice != null) 'invoice': invoice,
        'importantDates': importantDates,
        'keywords': keywords,
        'keyPoints': keyPoints,
        'extractedText': extractedText,
      };
}

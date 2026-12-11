import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';

class QrScanModel {
  final String id;
  final String userId;
  final String category;
  final String title;
  final String subtitle;
  final String rawValue;
  final String barcodeFormat;
  final Map<String, dynamic> parsedData;
  final String? linkedContactId;
  final DateTime createdAt;

  const QrScanModel({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    this.subtitle = '',
    required this.rawValue,
    this.barcodeFormat = 'QR_CODE',
    this.parsedData = const {},
    this.linkedContactId,
    required this.createdAt,
  });

  QrExtractionModel toExtraction() {
    return QrExtractionModel.fromJson({
      'category': category,
      'title': title,
      'subtitle': subtitle,
      ...parsedData,
    });
  }

  factory QrScanModel.fromJson(Map<String, dynamic> json) {
    final rawParsed = json['parsed_data'];
    return QrScanModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      category: (json['category'] ?? 'text').toString(),
      title: (json['title'] ?? 'Scanned QR').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      rawValue: (json['raw_value'] ?? '').toString(),
      barcodeFormat: (json['barcode_format'] ?? 'QR_CODE').toString(),
      parsedData: rawParsed is Map
          ? Map<String, dynamic>.from(rawParsed)
          : <String, dynamic>{},
      linkedContactId: json['linked_contact_id']?.toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

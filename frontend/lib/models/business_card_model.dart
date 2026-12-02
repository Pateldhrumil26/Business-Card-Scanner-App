class BusinessCardModel {
  final String id;
  final String originalImage;
  final String extractedText;
  final String processingStatus;
  final DateTime? createdAt;

  BusinessCardModel({
    required this.id,
    required this.originalImage,
    required this.extractedText,
    required this.processingStatus,
    this.createdAt,
  });

  factory BusinessCardModel.fromJson(Map<String, dynamic> json) {
    final created = json['createdAt'] ?? json['created_at'];
    return BusinessCardModel(
      id: json['_id'] ?? json['id'] ?? '',
      originalImage: json['originalImage'] ?? json['original_image'] ?? '',
      extractedText: json['extractedText'] ?? json['extracted_text'] ?? '',
      processingStatus: json['processingStatus'] ?? json['processing_status'] ?? 'completed',
      createdAt: created != null ? DateTime.tryParse(created.toString()) : null,
    );
  }
}

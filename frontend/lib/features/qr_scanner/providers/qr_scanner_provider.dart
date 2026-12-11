import 'package:flutter/material.dart';
import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';
import 'package:frontend/features/qr_scanner/models/qr_scan_model.dart';
import 'package:frontend/features/qr_scanner/services/qr_ai_service.dart';
import 'package:frontend/features/qr_scanner/services/qr_parser_service.dart';
import 'package:frontend/features/qr_scanner/services/qr_storage_service.dart';

class QrScannerProvider with ChangeNotifier {
  bool _isProcessing = false;
  String? _errorMessage;
  QrExtractionModel? _lastExtraction;
  QrScanModel? _lastSavedScan;

  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  QrExtractionModel? get lastExtraction => _lastExtraction;
  QrScanModel? get lastSavedScan => _lastSavedScan;

  /// Parses locally first; escalates to Gemini (`extract-qr`) only when unknown/complex.
  Future<QrExtractionModel?> processScannedCode({
    required String rawValue,
    String barcodeFormat = 'QR_CODE',
    bool autoSave = true,
  }) async {
    _isProcessing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      QrExtractionModel? extraction = QrParserService.parseLocally(
        rawValue,
        barcodeFormat: barcodeFormat,
      );

      if (extraction == null) {
        try {
          extraction = await QrAiService.extractWithGemini(
            rawValue: rawValue,
            barcodeFormat: barcodeFormat,
          );
        } catch (_) {
          // Graceful fallback to plain text if Gemini fails or key is missing
          extraction = QrExtractionModel(
            category: 'text',
            title: rawValue.length > 60
                ? '${rawValue.substring(0, 60)}...'
                : rawValue,
            subtitle: 'Scanned $barcodeFormat',
            fields: [QrFieldItem(label: 'Content', value: rawValue)],
          );
        }
      }

      _lastExtraction = extraction;

      if (autoSave) {
        try {
          _lastSavedScan = await QrStorageService.saveScan(
            rawValue: rawValue,
            barcodeFormat: barcodeFormat,
            extraction: extraction,
          );
        } catch (_) {}
      }

      _isProcessing = false;
      notifyListeners();
      return extraction;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isProcessing = false;
      notifyListeners();
      return null;
    }
  }
}

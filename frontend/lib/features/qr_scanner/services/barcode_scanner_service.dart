import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

class DetectedBarcodeResult {
  final String rawValue;
  final String format;

  const DetectedBarcodeResult({
    required this.rawValue,
    required this.format,
  });
}

class BarcodeScannerService {
  BarcodeScanner? _scanner;

  BarcodeScannerService() {
    if (!kIsWeb) {
      _scanner = BarcodeScanner(formats: [BarcodeFormat.all]);
    }
  }

  bool get isSupported => !kIsWeb;

  Future<List<DetectedBarcodeResult>> scanImagePath(String path) async {
    if (kIsWeb || _scanner == null) {
      throw UnsupportedError(
        'Live ML Kit barcode scanning is supported on Android and iOS.',
      );
    }

    final inputImage = InputImage.fromFilePath(path);
    final barcodes = await _scanner!.processImage(inputImage);
    return _mapBarcodes(barcodes);
  }

  Future<List<DetectedBarcodeResult>> scanInputImage(InputImage inputImage) async {
    if (kIsWeb || _scanner == null) return [];
    final barcodes = await _scanner!.processImage(inputImage);
    return _mapBarcodes(barcodes);
  }

  List<DetectedBarcodeResult> _mapBarcodes(List<Barcode> barcodes) {
    final results = <DetectedBarcodeResult>[];
    final seen = <String>{};
    for (final b in barcodes) {
      final raw = (b.rawValue ?? b.displayValue ?? '').trim();
      if (raw.isEmpty || seen.contains(raw)) continue;
      seen.add(raw);
      results.add(
        DetectedBarcodeResult(
          rawValue: raw,
          format: _formatName(b.format),
        ),
      );
    }
    return results;
  }

  String _formatName(BarcodeFormat fmt) {
    switch (fmt) {
      case BarcodeFormat.qrCode:
        return 'QR_CODE';
      case BarcodeFormat.ean8:
        return 'EAN_8';
      case BarcodeFormat.ean13:
        return 'EAN_13';
      case BarcodeFormat.upca:
        return 'UPC_A';
      case BarcodeFormat.upce:
        return 'UPC_E';
      case BarcodeFormat.code128:
        return 'CODE_128';
      case BarcodeFormat.code39:
        return 'CODE_39';
      case BarcodeFormat.code93:
        return 'CODE_93';
      case BarcodeFormat.codabar:
        return 'CODABAR';
      case BarcodeFormat.itf:
        return 'ITF';
      case BarcodeFormat.pdf417:
        return 'PDF417';
      case BarcodeFormat.aztec:
        return 'AZTEC';
      case BarcodeFormat.dataMatrix:
        return 'DATA_MATRIX';
      default:
        return 'QR_CODE';
    }
  }

  Future<void> dispose() async {
    await _scanner?.close();
  }
}

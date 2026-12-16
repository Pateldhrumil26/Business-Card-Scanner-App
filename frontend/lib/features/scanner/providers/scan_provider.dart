import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/utils/local_card_parser.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/scanner/models/extraction_result_model.dart';

enum ScanStage {
  idle,
  scanningCard,
  extractingText,
  aiAnalyzing,
  validating,
  ready,
  error,
}

class ScanProvider with ChangeNotifier {
  File? _scannedImageFile;
  File? _scannedBackImageFile;
  String _rawExtractedText = '';
  List<Map<String, dynamic>> _lastLineData = [];
  ContactModel? _extractedContact;
  CardExtractionResponse? _extractionResponse;
  List<String> _missingFields = [];
  String? _uploadedCardId;
  String? _cardImageUrl;
  String? _backCardImageUrl;

  bool _isProcessing = false;
  ScanStage _stage = ScanStage.idle;
  String _processingStatusText = '';
  String? _errorMessage;

  File? get scannedImageFile => _scannedImageFile;
  File? get scannedBackImageFile => _scannedBackImageFile;
  String get rawExtractedText => _rawExtractedText;
  ContactModel? get extractedContact => _extractedContact;
  CardExtractionResponse? get extractionResponse => _extractionResponse;
  String get extractionMethod => _extractionResponse?.extractionMethod ?? 'local_parser';
  String? get extractionModel => _extractionResponse?.model;
  ExtractionConfidence get confidence =>
      _extractionResponse?.primaryConfidence ?? const ExtractionConfidence();
  List<String> get warnings => _extractionResponse?.warnings ?? const [];
  bool get quotaExceeded => _extractionResponse?.quotaExceeded ?? false;
  List<String> get missingFields => _missingFields;
  String? get uploadedCardId => _uploadedCardId;
  String? get cardImageUrl => _cardImageUrl;
  String? get backCardImageUrl => _backCardImageUrl;

  bool get isProcessing => _isProcessing;
  ScanStage get stage => _stage;
  String get processingStatusText => _processingStatusText;
  String? get errorMessage => _errorMessage;

  /// Process captured/selected image(s):
  /// 1. Runs Google ML Kit Text Recognition on front (and optional back) image
  /// 2. Uploads images to Supabase Storage (`business-cards`)
  /// 3. Invokes Supabase Edge Function `extract-card` (with local parser fallback)
  Future<bool> processBusinessCardImage(File imageFile, {File? backImageFile}) async {
    _scannedImageFile = imageFile;
    _scannedBackImageFile = backImageFile;
    _isProcessing = true;
    _errorMessage = null;
    _extractionResponse = null;
    _stage = ScanStage.scanningCard;
    _processingStatusText = 'Scanning card...';
    notifyListeners();

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      // Step 1: Client-Side OCR (Front Side)
      _stage = ScanStage.extractingText;
      _processingStatusText = 'Extracting card text...';
      notifyListeners();

      final RecognizedText recognizedText = await _recognizeWithRetry(
        imageFile,
        textRecognizer,
      );

      String frontText = recognizedText.text;

      final List<Map<String, dynamic>> lineData = [];
      for (final block in recognizedText.blocks) {
        for (final line in block.lines) {
          final box = line.boundingBox;
          lineData.add({
            'text': line.text.trim(),
            'height': box.height,
            'width': box.width,
            'top': box.top,
            'left': box.left,
          });
        }
      }

      // Step 1b: Optional Back Side OCR
      String backText = '';
      if (backImageFile != null && await backImageFile.exists()) {
        _processingStatusText = 'Scanning back side with Google ML Kit...';
        notifyListeners();

        final RecognizedText backRecognizedText = await _recognizeWithRetry(
          backImageFile,
          textRecognizer,
        );
        backText = backRecognizedText.text;

        for (final block in backRecognizedText.blocks) {
          for (final line in block.lines) {
            final box = line.boundingBox;
            lineData.add({
              'text': line.text.trim(),
              'height': box.height,
              'width': box.width,
              'top': box.top,
              'left': box.left,
            });
          }
        }
      }

      _rawExtractedText = backText.isNotEmpty
          ? '$frontText\n\n--- BACK SIDE ---\n$backText'
          : frontText;

      if (_rawExtractedText.trim().isEmpty) {
        throw Exception(
          'No readable text was detected on the card. Please ensure good lighting and clear focus, then retake.',
        );
      }

      // Keep local preview paths until the user confirms "Save Contact to CRM"
      _uploadedCardId = null;
      _cardImageUrl = imageFile.path;
      _backCardImageUrl = backImageFile?.path;
      _lastLineData = lineData;

      await _runAiOrFallbackExtraction();

      _stage = ScanStage.ready;
      _processingStatusText = 'Ready for review';
      _isProcessing = false;
      notifyListeners();
      return true;
    } catch (e) {
      _stage = ScanStage.error;
      _errorMessage = 'OCR Processing error: $e';
    } finally {
      await textRecognizer.close();
    }

    _isProcessing = false;
    notifyListeners();
    return false;
  }

  /// Retries AI extraction using the already-captured raw OCR text.
  Future<bool> retryAiExtraction() async {
    if (_rawExtractedText.trim().isEmpty) return false;
    _isProcessing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _runAiOrFallbackExtraction();
      _stage = ScanStage.ready;
      _processingStatusText = 'Ready for review';
      _isProcessing = false;
      notifyListeners();
      return true;
    } catch (e) {
      _stage = ScanStage.error;
      _errorMessage = 'Retry failed: $e';
      _isProcessing = false;
      notifyListeners();
      return false;
    }
  }

  Future<String> _resolveUserGeminiApiKey() async {
    final user = SupabaseConfig.client.auth.currentUser;
    String key = (user?.userMetadata?['gemini_api_key'] ?? '').toString().trim();

    if (user != null) {
      try {
        final profile = await SupabaseConfig.client
            .from('profiles')
            .select('gemini_api_key')
            .eq('id', user.id)
            .maybeSingle();
        final dbKey = (profile?['gemini_api_key'] ?? '').toString().trim();
        if (dbKey.isNotEmpty) {
          key = dbKey;
        }
      } catch (_) {}
    }

    if (key.isEmpty) {
      throw Exception(
        'Gemini API key is not configured. Please ask your Admin to add a Gemini API key.',
      );
    }
    return key;
  }

  Future<void> _runAiOrFallbackExtraction() async {
    _stage = ScanStage.aiAnalyzing;
    _processingStatusText = 'Analyzing contact details...';
    notifyListeners();

    CardExtractionResponse response;
    try {
      final userGeminiApiKey = await _resolveUserGeminiApiKey();
      final fnRes = await SupabaseConfig.client.functions
          .invoke(
            'extract-card',
            body: {
              'rawText': _rawExtractedText,
              'cardId': _uploadedCardId,
              'lineData': _lastLineData,
              'geminiApiKey': userGeminiApiKey,
            },
          )
          .timeout(const Duration(seconds: 22));

      dynamic payload = fnRes.data;
      if (payload is String) {
        payload = jsonDecode(payload);
      }

      if (fnRes.status == 200 && payload is Map) {
        final mapPayload = Map<String, dynamic>.from(payload);
        if (mapPayload['contacts'] is List && (mapPayload['contacts'] as List).isNotEmpty) {
          response = CardExtractionResponse.fromEdgeJson(mapPayload);
        } else if (mapPayload['data'] is Map) {
          response = CardExtractionResponse.fromLocalParser(
            Map<String, dynamic>.from(mapPayload['data']),
            warnings: mapPayload['warnings'] is List
                ? List<String>.from(mapPayload['warnings'].map((e) => e.toString()))
                : const [],
            quotaExceeded: mapPayload['quotaExceeded'] == true,
          );
        } else {
          response = CardExtractionResponse.fromLocalParser(
            LocalCardParser.parse(_rawExtractedText, _lastLineData),
            warnings: const ['Using offline extraction for this card.'],
          );
        }
      } else {
        response = CardExtractionResponse.fromLocalParser(
          LocalCardParser.parse(_rawExtractedText, _lastLineData),
          warnings: const ['Using offline extraction — please review fields.'],
        );
      }
    } catch (fnErr) {
      debugPrint('[Edge Function Fallback to Local Parser]: $fnErr');
      response = CardExtractionResponse.fromLocalParser(
        LocalCardParser.parse(_rawExtractedText, _lastLineData),
        warnings: const ['Offline mode — please review extracted fields.'],
      );
    }

    _stage = ScanStage.validating;
    _processingStatusText = 'Validating extracted information...';
    notifyListeners();

    _extractionResponse = response;
    _missingFields = response.computeMissingFields();
    _extractedContact = response.toContactModel(
      businessCardId: _uploadedCardId,
      cardImageUrl: _cardImageUrl,
      backImageUrl: _backCardImageUrl,
    );
  }

  /// Runs ML Kit OCR and retries once on an EXIF-normalized JPEG if initial text is empty.
  Future<RecognizedText> _recognizeWithRetry(
    File imageFile,
    TextRecognizer textRecognizer,
  ) async {
    try {
      final initial = await textRecognizer.processImage(InputImage.fromFile(imageFile));
      if (initial.text.trim().isNotEmpty) return initial;
    } catch (e) {
      debugPrint('[ScanProvider OCR Initial Error]: $e');
    }

    File? tempFile;
    try {
      final bytes = await imageFile.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final oriented = img.bakeOrientation(decoded);
        final tempDir = await getTemporaryDirectory();
        tempFile = File(
          '${tempDir.path}/scan_ocr_retry_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        await tempFile.writeAsBytes(img.encodeJpg(oriented, quality: 95), flush: true);
        return await textRecognizer.processImage(InputImage.fromFile(tempFile));
      }
    } catch (e) {
      debugPrint('[ScanProvider OCR Retry Error]: $e');
    } finally {
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
    }

    return await textRecognizer.processImage(InputImage.fromFile(imageFile));
  }

  void updateExtractedContact(ContactModel updated) {
    _extractedContact = updated;
    notifyListeners();
  }

  void reset() {
    _scannedImageFile = null;
    _scannedBackImageFile = null;
    _rawExtractedText = '';
    _lastLineData = [];
    _extractedContact = null;
    _extractionResponse = null;
    _missingFields = [];
    _uploadedCardId = null;
    _cardImageUrl = null;
    _backCardImageUrl = null;
    _isProcessing = false;
    _stage = ScanStage.idle;
    _processingStatusText = '';
    _errorMessage = null;
    notifyListeners();
  }
}

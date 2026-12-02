import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../core/config/supabase_config.dart';
import '../core/services/supabase_storage_service.dart';
import '../core/utils/local_card_parser.dart';
import '../models/contact_model.dart';

class ScanProvider with ChangeNotifier {
  File? _scannedImageFile;
  File? _scannedBackImageFile;
  String _rawExtractedText = '';
  ContactModel? _extractedContact;
  List<String> _missingFields = [];
  String? _uploadedCardId;
  String? _cardImageUrl;
  String? _backCardImageUrl;

  bool _isProcessing = false;
  String _processingStatusText = '';
  String? _errorMessage;

  File? get scannedImageFile => _scannedImageFile;
  File? get scannedBackImageFile => _scannedBackImageFile;
  String get rawExtractedText => _rawExtractedText;
  ContactModel? get extractedContact => _extractedContact;
  List<String> get missingFields => _missingFields;
  String? get uploadedCardId => _uploadedCardId;
  String? get cardImageUrl => _cardImageUrl;
  String? get backCardImageUrl => _backCardImageUrl;

  bool get isProcessing => _isProcessing;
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
    _processingStatusText = 'Initializing Google ML Kit OCR...';
    notifyListeners();

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      // Step 1: Client-Side Google ML Kit OCR (Front Side)
      _processingStatusText = 'Scanning front side with Google ML Kit...';
      notifyListeners();

      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);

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

        final backInputImage = InputImage.fromFile(backImageFile);
        final RecognizedText backRecognizedText = await textRecognizer.processImage(backInputImage);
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

      // Step 2: Upload Card Image(s) to Supabase Storage
      _processingStatusText = 'Uploading card image(s) to Supabase Storage...';
      notifyListeners();

      try {
        final uploaded = await SupabaseStorageService.uploadBusinessCard(
          frontFile: imageFile,
          backFile: backImageFile,
          extractedText: _rawExtractedText,
        );

        if (uploaded != null) {
          _uploadedCardId = uploaded.cardId;
          _cardImageUrl = uploaded.imageUrl;
          _backCardImageUrl = uploaded.backImageUrl;
        }
      } catch (uploadErr) {
        debugPrint('[Supabase Storage Upload Soft Failure]: $uploadErr');
        _cardImageUrl = imageFile.path;
        _backCardImageUrl = backImageFile?.path;
      }

      // Step 3: Extract structured details via Supabase Edge Function (with local fallback)
      _processingStatusText = 'Structuring details (names, companies, numbers, services)...';
      notifyListeners();

      Map<String, dynamic> data;
      try {
        final fnRes = await SupabaseConfig.client.functions.invoke(
          'extract-card',
          body: {
            'rawText': _rawExtractedText,
            'cardId': _uploadedCardId,
            'lineData': lineData,
          },
        );

        if (fnRes.status == 200 && fnRes.data != null && fnRes.data['data'] != null) {
          data = Map<String, dynamic>.from(fnRes.data['data']);
        } else {
          data = LocalCardParser.parse(_rawExtractedText, lineData);
        }
      } catch (fnErr) {
        debugPrint('[Edge Function Fallback to Local Parser]: $fnErr');
        data = LocalCardParser.parse(_rawExtractedText, lineData);
      }

      _missingFields = List<String>.from(data['missingFields'] ?? []);

      final List<DetectedPerson> detectedPersons = [];
      if (data['detectedPersons'] != null && data['detectedPersons'] is List) {
        for (final p in data['detectedPersons']) {
          if (p is Map) {
            detectedPersons.add(DetectedPerson.fromJson(Map<String, dynamic>.from(p)));
          }
        }
      }

      _extractedContact = ContactModel(
        id: '',
        businessCardId: _uploadedCardId,
        cardImageUrl: _cardImageUrl,
        backImageUrl: _backCardImageUrl,
        personName: data['personName'] ?? '',
        companyName: data['companyName'] ?? '',
        designation: data['designation'] ?? '',
        phone: data['phone'] ?? '',
        alternativePhone: data['alternativePhone'] ?? '',
        email: data['email'] ?? '',
        website: data['website'] ?? '',
        address: data['address'] ?? '',
        city: data['city'] ?? '',
        state: data['state'] ?? '',
        country: data['country'] ?? 'India',
        gstNumber: data['gstNumber'] ?? '',
        category: data['category'] ?? 'Business',
        servicesOffered: data['servicesOffered'] ?? '',
        hasMultiplePersons: data['hasMultiplePersons'] == true || detectedPersons.length >= 2,
        detectedPersons: detectedPersons,
      );

      _isProcessing = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'OCR Processing error: $e';
    } finally {
      await textRecognizer.close();
    }

    _isProcessing = false;
    notifyListeners();
    return false;
  }

  void updateExtractedContact(ContactModel updated) {
    _extractedContact = updated;
    notifyListeners();
  }

  void reset() {
    _scannedImageFile = null;
    _scannedBackImageFile = null;
    _rawExtractedText = '';
    _extractedContact = null;
    _missingFields = [];
    _uploadedCardId = null;
    _cardImageUrl = null;
    _backCardImageUrl = null;
    _isProcessing = false;
    _errorMessage = null;
    notifyListeners();
  }
}

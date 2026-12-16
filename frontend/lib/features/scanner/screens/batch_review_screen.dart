import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/services/supabase_storage_service.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/core/utils/local_card_parser.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/scanner/models/extraction_result_model.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/widgets/app_text_field.dart';
import 'package:frontend/features/navigation/screens/main_navigation_screen.dart';

class BatchCardItem {
  final File photo;
  String rawText;
  List<Map<String, dynamic>> lineData;
  ContactModel contact;
  bool isApproved;
  bool isProcessing;
  String extractionMethod;
  String? extractionModel;
  double? confidence;
  List<String> warnings;
  String? error;

  BatchCardItem({
    required this.photo,
    this.rawText = '',
    this.lineData = const [],
    required this.contact,
    this.isApproved = true,
    this.isProcessing = false,
    this.extractionMethod = 'local_parser',
    this.extractionModel,
    this.confidence,
    this.warnings = const [],
    this.error,
  });
}

class BatchReviewScreen extends StatefulWidget {
  final List<File> photos;
  final Map<String, Map<String, dynamic>>? initialOcrByPath;

  const BatchReviewScreen({
    super.key,
    required this.photos,
    this.initialOcrByPath,
  });

  @override
  State<BatchReviewScreen> createState() => _BatchReviewScreenState();
}

class _BatchReviewScreenState extends State<BatchReviewScreen> {
  final List<BatchCardItem> _items = [];
  bool _isExtracting = true;
  bool _isSavingAll = false;
  String _selectedFolder = '';
  int _processedCount = 0;
  String _currentProcessingText = 'Initializing OCR...';
  TextRecognizer? _textRecognizer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startBatchExtraction();
      }
    });
  }

  @override
  void dispose() {
    _textRecognizer?.close();
    super.dispose();
  }

  /// Bakes EXIF orientation into a fresh JPEG and retries ML Kit OCR if the initial pass failed.
  Future<RecognizedText?> _retryOcrWithNormalizedImage(
    File photo,
    TextRecognizer textRecognizer,
  ) async {
    File? tempFile;
    try {
      final bytes = await photo.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final oriented = img.bakeOrientation(decoded);
      final tempDir = await getTemporaryDirectory();
      tempFile = File(
        '${tempDir.path}/ocr_retry_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(img.encodeJpg(oriented, quality: 95), flush: true);
      return await textRecognizer.processImage(InputImage.fromFile(tempFile));
    } catch (e) {
      debugPrint('[Batch OCR Retry Error]: $e');
      return null;
    } finally {
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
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

    return key;
  }

  Future<void> _startBatchExtraction() async {
    final userGeminiApiKey = await _resolveUserGeminiApiKey();

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    _textRecognizer = textRecognizer;
    final List<Map<String, dynamic>> batchPayload = [];
    final List<File> validPhotos = [];
    final List<String?> ocrErrors = [];

    try {
      for (int i = 0; i < widget.photos.length; i++) {
        final File photo = widget.photos[i];
        if (!mounted) break;

        setState(() {
          _processedCount = i;
          _currentProcessingText = 'Reading text on card ${i + 1} of ${widget.photos.length}...';
        });

        String rawText = '';
        List<Map<String, dynamic>> lineData = [];
        String? ocrError;

        final preOcr = widget.initialOcrByPath?[photo.path];
        if (preOcr != null && (preOcr['rawText'] ?? '').toString().trim().isNotEmpty) {
          rawText = preOcr['rawText'].toString();
          if (preOcr['lineData'] is List) {
            lineData = List<Map<String, dynamic>>.from(
              (preOcr['lineData'] as List).map((e) => Map<String, dynamic>.from(e)),
            );
          }
        } else {
          try {
            RecognizedText recognizedText = await textRecognizer.processImage(
              InputImage.fromFile(photo),
            );

            // Retry once with EXIF-baked normalized JPEG if ML Kit returned empty text
            if (recognizedText.text.trim().isEmpty) {
              recognizedText = await _retryOcrWithNormalizedImage(photo, textRecognizer) ?? recognizedText;
            }

            rawText = recognizedText.text;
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
          } catch (ocrErr) {
            debugPrint('[Batch OCR Local Error]: $ocrErr');
            ocrError = 'OCR error: $ocrErr';
            try {
              final retryText = await _retryOcrWithNormalizedImage(photo, textRecognizer);
              if (retryText != null && retryText.text.trim().isNotEmpty) {
                ocrError = null;
                rawText = retryText.text;
                for (final block in retryText.blocks) {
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
            } catch (retryErr) {
              ocrError = 'OCR error: $retryErr';
            }
          }
        }

        batchPayload.add({
          'index': i,
          'rawText': rawText,
          'lineData': lineData,
        });
        validPhotos.add(photo);
        ocrErrors.add(ocrError);
      }
    } finally {
      await textRecognizer.close();
      if (_textRecognizer == textRecognizer) {
        _textRecognizer = null;
      }
    }

    if (mounted) {
      setState(() {
        _currentProcessingText = 'Analyzing contact details...';
      });
    }

    // Process in manageable chunks of 5 cards so partial failures never abort the batch
    const int chunkSize = 5;
    final List<dynamic> results = [];
    for (int start = 0; start < batchPayload.length; start += chunkSize) {
      if (!mounted) break;
      final end = (start + chunkSize).clamp(0, batchPayload.length);
      final chunk = batchPayload.sublist(start, end);
      if (mounted) {
        setState(() {
          _currentProcessingText =
              'Analyzing cards ${start + 1}–$end of ${batchPayload.length}...';
        });
      }
      try {
        final fnRes = await SupabaseConfig.client.functions
            .invoke(
              'extract-card',
              body: {
                'cards': chunk,
                'geminiApiKey': userGeminiApiKey,
              },
            )
            .timeout(const Duration(seconds: 25));
        dynamic payload = fnRes.data;
        if (payload is String) {
          payload = jsonDecode(payload);
        }
        if (fnRes.status == 200 && payload is Map && payload['data'] is List) {
          results.addAll(payload['data'] as List);
        }
      } catch (fnErr) {
        debugPrint('[Batch Chunk $start-$end Fallback to Local Parser]: $fnErr');
      }
    }

    for (int i = 0; i < validPhotos.length; i++) {
      final photo = validPhotos[i];
      final rawText = (batchPayload[i]['rawText'] ?? '').toString();
      final lineData = batchPayload[i]['lineData'] is List
          ? List<Map<String, dynamic>>.from(batchPayload[i]['lineData'])
          : <Map<String, dynamic>>[];
      final resItem = results.firstWhere(
        (r) => r is Map && '${r['index']}' == '$i',
        orElse: () => null,
      );

      final item = _buildBatchCardItem(
        index: i,
        photo: photo,
        rawText: rawText,
        lineData: lineData,
        resItem: resItem is Map ? Map<String, dynamic>.from(resItem) : null,
        ocrError: ocrErrors[i],
      );
      _items.add(item);
    }

    if (mounted) {
      setState(() {
        _isExtracting = false;
      });
    }
  }

  BatchCardItem _buildBatchCardItem({
    required int index,
    required File photo,
    required String rawText,
    required List<Map<String, dynamic>> lineData,
    Map<String, dynamic>? resItem,
    String? ocrError,
  }) {
    String extractionMethod = 'local_parser';
    String? extractionModel;
    double? confidence;
    List<String> warnings = const [];
    ContactModel? contact;

    try {
      if (resItem != null &&
          resItem['contacts'] is List &&
          (resItem['contacts'] as List).isNotEmpty) {
        final resp = CardExtractionResponse.fromEdgeJson(resItem);
        extractionMethod = resp.extractionMethod;
        extractionModel = resp.model;
        confidence = resp.primaryConfidence.overall;
        warnings = resp.warnings;
        contact = resp.toContactModel(notes: 'Batch Scanned Card');
      } else if (resItem != null && resItem['extracted'] is Map) {
        final data = Map<String, dynamic>.from(resItem['extracted']);
        extractionMethod = (resItem['extractionMethod'] ?? 'local_parser').toString();
        extractionModel = resItem['model']?.toString();
        final hasAnyCore = [
          data['personName'],
          data['companyName'],
          data['phone'],
          data['email'],
        ].any((v) => v != null && v.toString().trim().isNotEmpty);

        final effectiveData =
            (!hasAnyCore && rawText.trim().isNotEmpty)
                ? LocalCardParser.parse(rawText, lineData)
                : data;

        final resp = CardExtractionResponse.fromLocalParser(effectiveData);
        confidence = resp.primaryConfidence.overall;
        contact = resp.toContactModel(notes: 'Batch Scanned Card');
      } else if (rawText.trim().isNotEmpty) {
        final localData = LocalCardParser.parse(rawText, lineData);
        final resp = CardExtractionResponse.fromLocalParser(
          localData,
          warnings: const ['Extracted offline — please review.'],
        );
        confidence = resp.primaryConfidence.overall;
        warnings = resp.warnings;
        contact = resp.toContactModel(notes: 'Batch Scanned Card');
      }
    } catch (e) {
      debugPrint('[Batch Card #$index Mapping Error]: $e');
      if (rawText.trim().isNotEmpty) {
        final localData = LocalCardParser.parse(rawText, lineData);
        contact = CardExtractionResponse.fromLocalParser(localData)
            .toContactModel(notes: 'Batch Scanned Card');
      }
    }

    if (contact == null ||
        (contact.personName.trim().isEmpty && contact.companyName.trim().isEmpty)) {
      final fallbackName = contact?.companyName.trim().isNotEmpty == true
          ? contact!.companyName.trim()
          : 'Card #${index + 1}';
      contact = (contact ??
              ContactModel(
                id: '',
                businessCardId: '',
                cardImageUrl: '',
                personName: fallbackName,
              ))
          .copyWith(personName: fallbackName);
    }

    final hasNoText = rawText.trim().isEmpty;
    return BatchCardItem(
      photo: photo,
      rawText: rawText,
      lineData: lineData,
      contact: contact,
      isApproved: true,
      extractionMethod: extractionMethod,
      extractionModel: extractionModel,
      confidence: confidence,
      warnings: warnings,
      error: hasNoText
          ? (ocrError ?? 'No text detected — tap retry or edit')
          : null,
    );
  }

  Future<void> _retrySingleCard(int index) async {
    if (index < 0 || index >= _items.length) return;
    final current = _items[index];
    if (current.isProcessing) return;

    setState(() {
      current.isProcessing = true;
      current.error = null;
    });

    String rawText = current.rawText;
    List<Map<String, dynamic>> lineData = current.lineData;
    String? ocrError;

    if (rawText.trim().isEmpty) {
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        var recognized = await textRecognizer.processImage(
          InputImage.fromFile(current.photo),
        );
        if (recognized.text.trim().isEmpty) {
          recognized =
              await _retryOcrWithNormalizedImage(current.photo, textRecognizer) ??
                  recognized;
        }
        rawText = recognized.text;
        lineData = [];
        for (final block in recognized.blocks) {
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
      } catch (e) {
        ocrError = 'OCR error: $e';
      } finally {
        await textRecognizer.close();
      }
    }

    Map<String, dynamic>? resItem;
    if (rawText.trim().isNotEmpty) {
      try {
        final userGeminiApiKey = await _resolveUserGeminiApiKey();
        final fnRes = await SupabaseConfig.client.functions
            .invoke('extract-card', body: {
              'rawText': rawText,
              'lineData': lineData,
              if (userGeminiApiKey.isNotEmpty) 'geminiApiKey': userGeminiApiKey,
            })
            .timeout(const Duration(seconds: 22));
        dynamic payload = fnRes.data;
        if (payload is String) payload = jsonDecode(payload);
        if (fnRes.status == 200 && payload is Map) {
          resItem = Map<String, dynamic>.from(payload);
        }
      } catch (e) {
        debugPrint('[Retry Card #$index Edge Error]: $e');
      }
    }

    if (!mounted) return;
    setState(() {
      _items[index] = _buildBatchCardItem(
        index: index,
        photo: current.photo,
        rawText: rawText,
        lineData: lineData,
        resItem: resItem,
        ocrError: ocrError,
      );
    });
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
    if (_items.isEmpty) {
      Navigator.of(context).pop();
    }
  }

  void _openEditDialog(int index) {
    final item = _items[index];
    final c = item.contact;

    final compCtrl = TextEditingController(text: c.companyName);
    final nameCtrl = TextEditingController(text: c.personName);
    final phoneCtrl = TextEditingController(text: c.phone);
    final altPhoneCtrl = TextEditingController(text: c.alternativePhone);
    final emailCtrl = TextEditingController(text: c.email);
    final websiteCtrl = TextEditingController(text: c.website);
    final addrCtrl = TextEditingController(text: c.address);
    final ScrollController scrollController = ScrollController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Header (Pinned at top)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'CARD #${index + 1}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Edit Contact Details',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close, color: AppColors.textSecondary),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, thickness: 0.8),

                // Middle Form Fields matching Review Extracted Details
                Flexible(
                  child: Scrollbar(
                    controller: scrollController,
                    thumbVisibility: true,
                    trackVisibility: true,
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomTextField(
                            controller: compCtrl,
                            label: 'Company Name',
                            hint: 'Company / Business Name',
                            prefixIcon: Icons.apartment_rounded,
                            isRequired: true,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: nameCtrl,
                            label: 'Person Name',
                            hint: 'Full Name',
                            prefixIcon: Icons.person_outline_rounded,
                            isRequired: true,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: phoneCtrl,
                            label: 'Mobile Number',
                            hint: '+91 98250 12345',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            isRequired: true,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: altPhoneCtrl,
                            label: 'Mobile 2 / Alt Phone (Optional)',
                            hint: '+91 98250 12345',
                            prefixIcon: Icons.smartphone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: emailCtrl,
                            label: 'Email ID',
                            hint: 'name@company.com',
                            prefixIcon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: websiteCtrl,
                            label: 'Website',
                            hint: 'https://www.company.com',
                            prefixIcon: Icons.language_outlined,
                            keyboardType: TextInputType.url,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: addrCtrl,
                            label: 'Business Address',
                            hint: 'Office No, Building, Area, City, State, PIN',
                            prefixIcon: Icons.location_on_outlined,
                            keyboardType: TextInputType.multiline,
                            minLines: 2,
                            maxLines: null,
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1, thickness: 0.8),

                // Pinned Bottom Action Buttons (Always visible and never clipped)
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          onPressed: () {
                            setState(() {
                              item.contact = c.copyWith(
                                companyName: compCtrl.text.trim(),
                                personName: nameCtrl.text.trim(),
                                phone: phoneCtrl.text.trim(),
                                alternativePhone: altPhoneCtrl.text.trim(),
                                email: emailCtrl.text.trim(),
                                website: websiteCtrl.text.trim(),
                                address: addrCtrl.text.trim(),
                              );
                            });
                            Navigator.of(ctx).pop();
                          },
                          child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFullPhoto(File photo, int index) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Card #${index + 1} Photo',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, color: Colors.white, size: 22),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.black,
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Image.file(
                    photo,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Pinch to zoom card',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAllApproved() async {
    final approvedItems = _items.where((it) => it.isApproved).toList();
    if (approvedItems.isEmpty) {
      Helpers.showSnackBar(context, 'Please select at least one card to save.', isError: true);
      return;
    }

    setState(() => _isSavingAll = true);

    final contactProvider = Provider.of<ContactProvider>(context, listen: false);
    final dashProvider = Provider.of<DashboardProvider>(context, listen: false);
    final subProvider = Provider.of<SubscriptionProvider>(context, listen: false);

    if (subProvider.hasLoaded && subProvider.hasReachedMonthlyScanLimit) {
      setState(() => _isSavingAll = false);
      Helpers.showSnackBar(
        context,
        'Monthly scan limit reached (${subProvider.monthlyScansUsed}/${subProvider.monthlyScanLimit}). Upgrade your plan to save more cards.',
        isError: true,
      );
      return;
    }

    // 0. Filter out duplicates (matching mobile number ONLY for this user, in DB or earlier in batch)
    final seenPhones = await contactProvider.fetchExistingPhones();
    final List<BatchCardItem> uniqueItems = [];
    int skippedDuplicates = 0;

    for (final item in approvedItems) {
      final p1 = ContactProvider.normalizePhone(item.contact.phone);
      final p2 = ContactProvider.normalizePhone(item.contact.alternativePhone);

      final isDupPhone = (p1.isNotEmpty && seenPhones.contains(p1)) ||
          (p2.isNotEmpty && seenPhones.contains(p2));

      if (isDupPhone) {
        skippedDuplicates++;
        continue;
      }

      if (p1.isNotEmpty) seenPhones.add(p1);
      if (p2.isNotEmpty) seenPhones.add(p2);
      uniqueItems.add(item);
    }

    if (uniqueItems.isEmpty) {
      if (mounted) {
        setState(() => _isSavingAll = false);
        Helpers.showSnackBar(
          context,
          'All selected cards already exist in your contacts. Duplicate entries were not stored.',
          isError: true,
        );
      }
      return;
    }

    if (uniqueItems.length > subProvider.remainingMonthlyScans) {
      if (mounted) {
        setState(() => _isSavingAll = false);
        Helpers.showSnackBar(
          context,
          'Only ${subProvider.remainingMonthlyScans} scan(s) remaining in your current plan quota (${uniqueItems.length} selected).',
          isError: true,
        );
      }
      return;
    }

    // 1. Upload card photos to Supabase Storage (only for unique non-duplicate cards)
    final List<ContactModel> contactsToSave = [];

    for (int i = 0; i < uniqueItems.length; i++) {
      final item = uniqueItems[i];
      String cardImageUrl = '';
      String uploadedCardId = '';

      try {
        final uploaded = await SupabaseStorageService.uploadBusinessCard(
          frontFile: item.photo,
          extractedText: item.rawText,
          extractionMethod: item.extractionMethod,
          extractionModel: item.extractionModel,
          extractionConfidence: item.confidence,
        );
        if (uploaded != null) {
          uploadedCardId = uploaded.cardId;
          cardImageUrl = uploaded.imageUrl;
        }
      } catch (uploadErr) {
        debugPrint('[Batch Supabase Upload Soft Failure]: $uploadErr');
      }

      contactsToSave.add(item.contact.copyWith(
        cardImageUrl: cardImageUrl.isNotEmpty ? cardImageUrl : item.photo.path,
        businessCardId: uploadedCardId.isNotEmpty ? uploadedCardId : null,
      ));
    }

    // 2. Bulk Save Contacts via Supabase
    final folderedContacts = _selectedFolder.trim().isEmpty
        ? contactsToSave
        : contactsToSave
            .map(
              (c) => ContactModel(
                id: c.id,
                businessCardId: c.businessCardId,
                cardImageUrl: c.cardImageUrl,
                backImageUrl: c.backImageUrl,
                personName: c.personName,
                companyName: c.companyName,
                designation: c.designation,
                phone: c.phone,
                alternativePhone: c.alternativePhone,
                email: c.email,
                website: c.website,
                address: c.address,
                city: c.city,
                state: c.state,
                country: c.country,
                gstNumber: c.gstNumber,
                category: c.category,
                folderName: _selectedFolder.trim(),
                servicesOffered: c.servicesOffered,
                notes: c.notes,
                hasMultiplePersons: c.hasMultiplePersons,
                detectedPersons: c.detectedPersons,
                createdAt: c.createdAt,
              ),
            )
            .toList();
    final savedCount = await contactProvider.createBatchContacts(folderedContacts);

    if (!mounted) return;

    setState(() => _isSavingAll = false);

    dashProvider.fetchDashboardData();

    if (savedCount > 0) {
      subProvider.incrementMonthlyScansUsed(uniqueItems.length);
      final msg = skippedDuplicates > 0
          ? 'Saved $savedCount new contact(s). Skipped $skippedDuplicates duplicate(s).'
          : 'Successfully saved $savedCount contacts!';
      Helpers.showSnackBar(
        context,
        msg,
        isSuccess: true,
      );

      // Return to main app (Contacts tab)
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const MainNavigationScreen(initialIndex: 3), // Contacts list tab
        ),
        (route) => false,
      );
    } else {
      Helpers.showSnackBar(
        context,
        contactProvider.errorMessage ?? 'Failed to save contacts in batch.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isExtracting) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Processing Batch Cards'),
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 60,
                  height: 60,
                  child: CircularProgressIndicator(strokeWidth: 3.5, color: AppColors.primary),
                ),
                const SizedBox(height: 24),
                Text(
                  _currentProcessingText,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '${_processedCount} of ${widget.photos.length} cards extracted',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                LinearProgressIndicator(
                  value: widget.photos.isNotEmpty ? (_processedCount / widget.photos.length) : 0,
                  backgroundColor: AppColors.border,
                  color: AppColors.accent,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final approvedCount = _items.where((it) => it.isApproved).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Batch Review (${_items.length} Cards)',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          // Modern Summary & Select All Bar
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: AppColors.accent, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_items.length} Cards Extracted',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      const Text(
                        'Tap photo to zoom • Tap edit to adjust',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                // Select All / Deselect All Toggle Chip
                InkWell(
                  onTap: () {
                    final allApproved = _items.every((it) => it.isApproved);
                    setState(() {
                      for (final item in _items) {
                        item.isApproved = !allApproved;
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _items.every((it) => it.isApproved)
                          ? AppColors.primary
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _items.every((it) => it.isApproved)
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          size: 13,
                          color: _items.every((it) => it.isApproved) ? Colors.white : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _items.every((it) => it.isApproved) ? 'Deselect All' : 'Select All',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _items.every((it) => it.isApproved) ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Card List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _items[index];
                final c = item.contact;

                return Container(
                  decoration: BoxDecoration(
                    color: item.isApproved ? Colors.white : const Color(0xFFFAFAFA),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: item.isApproved
                          ? AppColors.accent.withValues(alpha: 0.4)
                          : AppColors.border,
                      width: item.isApproved ? 1.5 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: item.isApproved
                            ? AppColors.accent.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.02),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Card Header Row (Tappable to toggle selection)
                      InkWell(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        onTap: () {
                          setState(() {
                            item.isApproved = !item.isApproved;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                          child: Row(
                            children: [
                              // Check Circle Icon
                              Icon(
                                item.isApproved
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: item.isApproved ? AppColors.accent : AppColors.textMuted,
                                size: 22,
                              ),
                              const SizedBox(width: 8),

                              // Card # Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: item.isApproved
                                      ? AppColors.accent.withValues(alpha: 0.1)
                                      : AppColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'CARD #${index + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: item.isApproved ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Status Chip
                              if (item.isProcessing)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Processing...',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                )
                              else if (item.error != null && item.error!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.warning_amber_rounded, size: 11, color: Color(0xFFB45309)),
                                      SizedBox(width: 3),
                                      Text(
                                        'Needs Review',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (item.isApproved)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check,
                                        size: 10,
                                        color: Color(0xFF16A34A),
                                      ),
                                      SizedBox(width: 3),
                                      Text(
                                        'Ready',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceVariant,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Skipped',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),

                              const Spacer(),

                              if (item.error != null || item.extractionMethod != 'gemini')
                                IconButton(
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(4),
                                  icon: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFFB45309)),
                                  ),
                                  tooltip: 'Retry extraction',
                                  onPressed: item.isProcessing ? null : () => _retrySingleCard(index),
                                ),
                              if (item.error != null || item.extractionMethod != 'gemini')
                                const SizedBox(width: 4),

                              // Edit Button (soft circular badge)
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(alpha: 0.08),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.edit_rounded, size: 16, color: AppColors.accent),
                                ),
                                tooltip: 'Edit details',
                                onPressed: () => _openEditDialog(index),
                              ),
                              const SizedBox(width: 4),

                              // Delete Button (soft circular badge)
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.08),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent),
                                ),
                                tooltip: 'Remove card',
                                onPressed: () => _removeItem(index),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Subtle divider
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Divider(
                          height: 1,
                          thickness: 0.8,
                          color: AppColors.border.withValues(alpha: 0.6),
                        ),
                      ),

                      // Card Body: Photo Thumbnail + Extracted Details
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Card Photo Thumbnail
                            GestureDetector(
                              onTap: () => _showFullPhoto(item.photo, index),
                              child: Stack(
                                children: [
                                  Container(
                                    width: 96,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: AppColors.border),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.05),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: Image.file(
                                        item.photo,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 3,
                                    right: 3,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Icon(
                                        Icons.zoom_in_rounded,
                                        color: Colors.white,
                                        size: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 14),

                            // Extracted Fields Column
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Person Name
                                  Text(
                                    c.personName.isNotEmpty ? c.personName : '— (No Name Detected)',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: c.personName.isNotEmpty
                                          ? AppColors.textPrimary
                                          : AppColors.textMuted,
                                      letterSpacing: -0.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (item.error != null && item.error!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      item.error!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFB45309),
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],

                                  // Designation
                                  if (c.designation.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      c.designation,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.accent,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],

                                  // Company Name
                                  if (c.companyName.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.apartment_rounded,
                                          size: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            c.companyName,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  // Phone Number
                                  if (c.phone.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.phone_rounded,
                                          size: 12,
                                          color: Color(0xFF10B981),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          c.phone,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  // Email
                                  if (c.email.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.mail_outline_rounded,
                                          size: 12,
                                          color: AppColors.accent,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            c.email,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Bottom Action Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: approvedCount > 0 ? const Color(0xFF10B981) : Colors.grey,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$approvedCount of ${_items.length} selected',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Direct sync to Contacts',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 2,
                    ),
                    icon: _isSavingAll
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      _isSavingAll ? 'Saving...' : 'Save Contacts ($approvedCount)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    onPressed: (_isSavingAll || approvedCount == 0) ? null : _saveAllApproved,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Consumer<ContactProvider>(
                builder: (context, cp, _) {
                  final folders = cp.allFolderNames;
                  final currentVal =
                      folders.contains(_selectedFolder) ? _selectedFolder : '';
                  return DropdownButtonFormField<String>(
                    value: currentVal,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Save All to Folder (Optional)',
                      prefixIcon: Icon(Icons.folder_outlined, size: 18),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('No Folder')),
                      ...folders.map(
                        (f) => DropdownMenuItem(
                          value: f,
                          child: Text(f, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedFolder = v ?? ''),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);
}
}

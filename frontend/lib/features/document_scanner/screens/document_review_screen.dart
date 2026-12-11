import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/features/document_scanner/models/ai_document_result.dart';
import 'package:frontend/features/document_scanner/services/document_pdf_service.dart';
import 'package:frontend/features/document_scanner/services/document_storage_service.dart';
import 'package:frontend/features/document_scanner/services/gemini_document_service.dart';

class DocumentReviewScreen extends StatefulWidget {
  final List<Uint8List> pageImages;
  final List<String> pageTexts;

  const DocumentReviewScreen({
    super.key,
    required this.pageImages,
    required this.pageTexts,
  });

  @override
  State<DocumentReviewScreen> createState() => _DocumentReviewScreenState();
}

class _DocumentReviewScreenState extends State<DocumentReviewScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _ocrController;
  late List<Uint8List> _pages;
  AiDocumentResult? _aiResult;
  bool _isAnalyzing = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _pages = List<Uint8List>.from(widget.pageImages);
    final combinedText = widget.pageTexts
        .where((t) => t.isNotEmpty)
        .join('\n\n--- Page Break ---\n\n');
    _titleController = TextEditingController(text: 'Scanned Document');
    _ocrController = TextEditingController(text: combinedText);
    _runAiAnalysis();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _ocrController.dispose();
    super.dispose();
  }

  Future<void> _runAiAnalysis() async {
    setState(() => _isAnalyzing = true);
    try {
      final result = await GeminiDocumentService.analyzeDocument(
        extractedText: _ocrController.text,
        firstPageBytes: _pages.isNotEmpty ? _pages.first : null,
      );
      if (!mounted) return;
      setState(() {
        _aiResult = result;
        _titleController.text = result.documentTitle;
        if (result.cleanedText.trim().isNotEmpty) {
          _ocrController.text = result.cleanedText.trim();
        }
      });
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          'AI analysis: ${e.toString().replaceFirst('Exception: ', '')}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _previewAndSharePdf() async {
    try {
      final pdfBytes = await DocumentPdfService.generateCleanWhitePdf(
        title: _titleController.text.trim(),
        extractedText: _ocrController.text,
        aiResult: _aiResult,
      );
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: '${_titleController.text.trim().replaceAll(' ', '_')}.pdf',
      );
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'PDF export failed: $e', isError: true);
      }
    }
  }

  Future<void> _saveToSupabase() async {
    setState(() => _isSaving = true);
    try {
      final pdfBytes = await DocumentPdfService.generateCleanWhitePdf(
        title: _titleController.text.trim(),
        extractedText: _ocrController.text,
        aiResult: _aiResult,
      );
      final ai = _aiResult ??
          AiDocumentResult(
            documentType: 'general',
            documentTitle: _titleController.text.trim(),
            extractedText: _ocrController.text,
          );
      await DocumentStorageService.saveDocument(
        documentName: _titleController.text.trim().isEmpty
            ? 'Scanned Document'
            : _titleController.text.trim(),
        aiResult: ai,
        extractedText: _ocrController.text,
        pageImages: _pages,
        pdfBytes: pdfBytes,
      );
      if (!mounted) return;
      Helpers.showSnackBar(
        context,
        'Saved "${_titleController.text.trim()}" to Document Library!',
        isSuccess: true,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = _aiResult?.invoice;
    final badgeText = _isAnalyzing
        ? 'Analyzing...'
        : _aiResult != null
            ? '${_aiResult!.displayCategory} • ${(_aiResult!.confidence * 100).toStringAsFixed(0)}% AI'
            : 'OCR Ready';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        toolbarHeight: 64,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Row(
          children: [
            Material(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(12),
                child: const SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(
                    LucideIcons.arrowLeft,
                    size: 17,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Document Review',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Verify OCR before saving PDF',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: GestureDetector(
                onTap: _isAnalyzing ? null : _runAiAnalysis,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // AI Enhancement Notification Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.blueTint.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFBFDBFE),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: _isAnalyzing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            LucideIcons.sparkles,
                            color: Colors.white,
                            size: 16,
                          ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isAnalyzing
                              ? 'Analyzing with Gemini AI...'
                              : 'Handwriting & Layout Enhanced',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _aiResult != null && _aiResult!.summary.isNotEmpty
                              ? _aiResult!.summary
                              : 'AI straightened page edges and converted notes into clean computer-typed A4 format.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Scanned Page Thumbnails
            if (_pages.isNotEmpty) ...[
              SizedBox(
                height: 96,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pages.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) => Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.memory(
                            _pages[idx],
                            width: 72,
                            height: 96,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      if (_pages.length > 1)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => setState(() => _pages.removeAt(idx)),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.x,
                                color: Colors.white,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Invoice Structured View (when invoice fields are extracted)
            if (invoice != null &&
                (invoice['invoiceNumber'] != null ||
                    invoice['invoiceDate'] != null ||
                    (invoice['totals'] is Map &&
                        invoice['totals']['grandTotal'] != null))) ...[
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'EXTRACTED INVOICE DETAILS',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (invoice['invoiceNumber'] != null)
                      Text(
                        'Invoice #: ${invoice['invoiceNumber']}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    if (invoice['invoiceDate'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          'Date: ${invoice['invoiceDate']}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ),
                    if (invoice['totals'] is Map &&
                        invoice['totals']['grandTotal'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Grand Total: ${invoice['totals']['grandTotal']}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandBlue,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // White A4 Paper Preview Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'A4 WHITE PAPER PREVIEW',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(
                        '${_pages.isEmpty ? 1 : _pages.length} ${_pages.length == 1 ? 'Page' : 'Pages'} • Portrait',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Document Title',
                      prefixIcon: const Icon(LucideIcons.pencil, size: 15),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _ocrController,
                      maxLines: null,
                      minLines: 6,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: AppColors.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        hintText: 'Extracted A4 text appears here...',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                flex: 10,
                child: PressableScale(
                  onTap: _previewAndSharePdf,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.download, size: 15, color: AppColors.textPrimary),
                        SizedBox(width: 6),
                        Text(
                          'Export A4 PDF',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 13,
                child: PressableScale(
                  onTap: _isSaving ? null : _saveToSupabase,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: AppColors.cardShadow,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _isSaving ? 'Saving...' : 'Save to Docs',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

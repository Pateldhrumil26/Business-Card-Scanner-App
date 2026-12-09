import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/helpers.dart';
import '../models/ai_document_result.dart';
import '../services/document_pdf_service.dart';
import '../services/document_storage_service.dart';
import '../services/gemini_document_service.dart';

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
  bool _searchablePdf = true;
  PdfPageFormat _pdfFormat = PdfPageFormat.a4;

  @override
  void initState() {
    super.initState();
    _pages = List<Uint8List>.from(widget.pageImages);
    final combinedText = widget.pageTexts.where((t) => t.isNotEmpty).join('\n\n--- Page Break ---\n\n');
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
      Helpers.showSnackBar(context, 'Document & PDF saved to cloud!', isSuccess: true);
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('AI Document Review'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: 'Retry AI Analysis',
            onPressed: _isAnalyzing ? null : _runAiAnalysis,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Page Thumbnails
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) => Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _pages[idx],
                          width: 82,
                          height: 110,
                          fit: BoxFit.cover,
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
                              child: const Icon(Icons.close, color: Colors.white, size: 14),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_isAnalyzing)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 12),
                        Text('Analyzing document with Gemini AI...'),
                      ],
                    ),
                  ),
                ),

              // Title & AI Classification
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_aiResult != null) ...[
                      Wrap(
                        spacing: 8,
                        children: [
                          Chip(
                            label: Text(_aiResult!.displayCategory),
                            backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
                          ),
                          Chip(
                            label: Text('Confidence: ${(_aiResult!.confidence * 100).toStringAsFixed(0)}%'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Document Title',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (_aiResult != null && _aiResult!.summary.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('AI Summary', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(_aiResult!.summary, style: const TextStyle(color: AppColors.textSecondary)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Invoice Structured View (only when invoice has actual values)
              if (invoice != null &&
                  (invoice['invoiceNumber'] != null ||
                      invoice['invoiceDate'] != null ||
                      (invoice['totals'] is Map && invoice['totals']['grandTotal'] != null))) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Extracted Invoice Details',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      if (invoice['invoiceNumber'] != null)
                        Text('Invoice #: ${invoice['invoiceNumber']}'),
                      if (invoice['invoiceDate'] != null)
                        Text('Date: ${invoice['invoiceDate']}'),
                      if (invoice['totals'] is Map && invoice['totals']['grandTotal'] != null)
                        Text(
                          'Grand Total: ${invoice['totals']['grandTotal']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Computer-Typed Document Preview
              if (_ocrController.text.trim().isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Computer-Typed Document',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _ocrController.text.trim(),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // PDF Options
              SwitchListTile(
                title: const Text('Searchable PDF (Embed OCR Text Layer)'),
                value: _searchablePdf,
                onChanged: (v) => setState(() => _searchablePdf = v),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _previewAndSharePdf,
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Export PDF'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveToSupabase,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(_isSaving ? 'Saving...' : 'Save Document'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

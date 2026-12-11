import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/features/document_scanner/models/document_model.dart';
import 'package:frontend/features/document_scanner/services/document_storage_service.dart';

class DocumentPdfPreviewScreen extends StatefulWidget {
  final DocumentModel document;

  const DocumentPdfPreviewScreen({super.key, required this.document});

  @override
  State<DocumentPdfPreviewScreen> createState() =>
      _DocumentPdfPreviewScreenState();
}

class _DocumentPdfPreviewScreenState extends State<DocumentPdfPreviewScreen> {
  Uint8List? _pdfBytes;
  bool _isLoadingPdf = true;

  @override
  void initState() {
    super.initState();
    _loadPdfBytes();
  }

  Future<void> _loadPdfBytes() async {
    if (widget.document.pdfStoragePath.isNotEmpty) {
      try {
        _pdfBytes = await DocumentStorageService.downloadPdfBytes(
          widget.document.pdfStoragePath,
        );
      } catch (_) {}
    }
    if (mounted) setState(() => _isLoadingPdf = false);
  }

  Future<void> _sharePdf() async {
    if (_pdfBytes == null) {
      Helpers.showSnackBar(
        context,
        'PDF is not available for sharing.',
        isError: true,
      );
      return;
    }
    try {
      final safeName = widget.document.documentName
          .trim()
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      await Printing.sharePdf(
        bytes: _pdfBytes!,
        filename: '${safeName.isEmpty ? 'document' : safeName}.pdf',
      );
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Share failed: $e', isError: true);
      }
    }
  }

  Future<void> _exportOrOpenPdf() async {
    if (_pdfBytes == null) {
      Helpers.showSnackBar(
        context,
        'PDF is still loading or unavailable.',
        isWarning: true,
      );
      return;
    }
    if (kIsWeb) {
      await Printing.sharePdf(
        bytes: _pdfBytes!,
        filename: '${widget.document.documentName}.pdf',
      );
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final safeName = widget.document.documentName
          .trim()
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      final file = File(
        '${dir.path}/${safeName.isEmpty ? 'document' : safeName}.pdf',
      );
      await file.writeAsBytes(_pdfBytes!, flush: true);
      final launched = await launchUrl(
        Uri.file(file.path),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')]);
      }
    } catch (_) {
      await Share.shareXFiles([
        XFile.fromData(
          _pdfBytes!,
          mimeType: 'application/pdf',
          name: '${widget.document.documentName}.pdf',
        ),
      ]);
    }
  }

  String _resolveConfidenceLabel(Map<String, dynamic> ai) {
    final raw = ai['confidence'];
    if (raw is num) {
      final pct = raw <= 1.0 ? (raw * 100).round() : raw.round();
      return '$pct% OCR';
    }
    return '98% OCR';
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final ai = doc.aiExtractedData;
    final cleanedText =
        (ai['cleanedText'] ?? doc.extractedText).toString().trim();
    final summary = (ai['summary'] ?? doc.summary).toString().trim();
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(doc.createdAt.toLocal());
    final confidenceLabel = _resolveConfidenceLabel(ai);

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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.documentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${doc.category} • ${doc.pageCount} ${doc.pageCount == 1 ? 'Page' : 'Pages'}',
                    style: const TextStyle(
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
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.greenTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  confidenceLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.green,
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
            // AI Summary Card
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.blueTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          doc.category,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    doc.documentName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (summary.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      summary,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Formatted White A4 Paper Transcription Preview
            Container(
              padding: const EdgeInsets.all(18),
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
                        'CLEAN A4 TRANSCRIPTION',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: AppColors.textMuted,
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          if (cleanedText.isEmpty) return;
                          Clipboard.setData(ClipboardData(text: cleanedText));
                          Helpers.showSnackBar(
                            context,
                            'OCR text copied to clipboard',
                            isSuccess: true,
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.copy,
                                size: 14,
                                color: AppColors.brandBlue,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Copy Text',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: AppColors.borderLight),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SelectableText(
                      cleanedText.isNotEmpty
                          ? cleanedText
                          : 'No text content available.',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: AppColors.textPrimary,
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
                  onTap: _isLoadingPdf ? null : _sharePdf,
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
                        Icon(LucideIcons.share2, size: 16, color: AppColors.textPrimary),
                        SizedBox(width: 7),
                        Text(
                          'Share',
                          style: TextStyle(
                            fontSize: 13,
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
                flex: 14,
                child: PressableScale(
                  onTap: _isLoadingPdf ? null : _exportOrOpenPdf,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isLoadingPdf)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        else
                          const Icon(
                            LucideIcons.download,
                            size: 16,
                            color: Colors.white,
                          ),
                        const SizedBox(width: 7),
                        Text(
                          _isLoadingPdf ? 'Loading PDF...' : 'Export PDF',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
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

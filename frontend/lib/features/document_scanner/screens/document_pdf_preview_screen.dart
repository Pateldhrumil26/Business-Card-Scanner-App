import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/helpers.dart';
import '../models/document_model.dart';
import '../services/document_storage_service.dart';

class DocumentPdfPreviewScreen extends StatefulWidget {
  final DocumentModel document;

  const DocumentPdfPreviewScreen({super.key, required this.document});

  @override
  State<DocumentPdfPreviewScreen> createState() => _DocumentPdfPreviewScreenState();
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
      Helpers.showSnackBar(context, 'PDF is not available for sharing.', isError: true);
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

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final ai = doc.aiExtractedData;
    final cleanedText = (ai['cleanedText'] ?? doc.extractedText).toString().trim();
    final summary = (ai['summary'] ?? doc.summary).toString().trim();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(doc.documentName),
        actions: [
          if (_isLoadingPdf)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_pdfBytes != null) ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'View PDF',
              onPressed: () async {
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
                  final file = File('${dir.path}/${safeName.isEmpty ? 'document' : safeName}.pdf');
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
                    XFile.fromData(_pdfBytes!, mimeType: 'application/pdf', name: '${widget.document.documentName}.pdf'),
                  ]);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share PDF',
              onPressed: _sharePdf,
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.documentName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  doc.category.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandBlue,
                  ),
                ),
                const Divider(height: 24),
                if (summary.isNotEmpty) ...[
                  const Text(
                    'Summary',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Document Content',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  cleanedText.isNotEmpty ? cleanedText : 'No text content available.',
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

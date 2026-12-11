import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/document_scanner_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/document_scanner/services/document_ocr_service.dart';
import 'package:frontend/features/document_scanner/screens/document_library_screen.dart';
import 'package:frontend/features/document_scanner/screens/document_review_screen.dart';

class DocumentHomeScreen extends StatefulWidget {
  const DocumentHomeScreen({super.key});

  @override
  State<DocumentHomeScreen> createState() => _DocumentHomeScreenState();
}

class _DocumentHomeScreenState extends State<DocumentHomeScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isBusy = false;

  Future<void> _scanWithCamera() async {
    if (kIsWeb) {
      Helpers.showSnackBar(
        context,
        'ML Kit camera scanning runs on Android/iOS. Use Import Images on Web.',
        isError: true,
      );
      return;
    }
    setState(() => _isBusy = true);
    try {
      final files = await DocumentScannerHelper.scanCards(isBatch: true, pageLimit: 20);
      if (files.isEmpty || !mounted) return;
      final paths = files.map((f) => f.path).toList();
      final bytesList = <Uint8List>[];
      for (final f in files) {
        bytesList.add(await f.readAsBytes());
      }
      final texts = await DocumentOcrService.extractPagesText(paths);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DocumentReviewScreen(
            pageImages: bytesList,
            pageTexts: texts,
          ),
        ),
      );
    } catch (e) {
      final cancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !cancelled) {
        Helpers.showSnackBar(context, 'Scanner error: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importFromGallery() async {
    setState(() => _isBusy = true);
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isEmpty || !mounted) return;
      final bytesList = <Uint8List>[];
      final paths = <String>[];
      for (final x in picked) {
        bytesList.add(await x.readAsBytes());
        if (!kIsWeb) paths.add(File(x.path).path);
      }
      final texts = kIsWeb
          ? List.filled(bytesList.length, '')
          : await DocumentOcrService.extractPagesText(paths);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DocumentReviewScreen(
            pageImages: bytesList,
            pageTexts: texts,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Import failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('AI Document Scanner & PDF')),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _actionCard(
                  icon: Icons.document_scanner_outlined,
                  color: AppColors.brandBlue,
                  title: 'Scan Document (Multi-Page)',
                  subtitle:
                      'Scan invoices, bills, receipts, letters & agreements with auto-crop, OCR & Gemini AI.',
                  buttonLabel: 'Start Document Scan',
                  onTap: _isBusy ? () {} : _scanWithCamera,
                ),
                const SizedBox(height: 14),
                _actionCard(
                  icon: Icons.photo_library_outlined,
                  color: AppColors.success,
                  title: 'Import Images',
                  subtitle: 'Import one or more document photos from gallery to extract & convert to PDF.',
                  buttonLabel: 'Import from Gallery',
                  onTap: _isBusy ? () {} : _importFromGallery,
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.folder_copy_outlined, color: AppColors.brandBlue),
                    title: const Text('Document Library', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Search, filter, ask AI, and manage saved PDFs'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DocumentLibraryScreen()),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isBusy)
            Container(
              color: Colors.black38,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(onPressed: onTap, child: Text(buttonLabel)),
          ),
        ],
      ),
    );
  }
}

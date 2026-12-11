import 'dart:io';
import 'package:flutter/material.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/document_scanner_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/scanner/screens/ocr_processing_screen.dart';

class SingleCardScanScreen extends StatefulWidget {
  const SingleCardScanScreen({super.key});

  @override
  State<SingleCardScanScreen> createState() => _SingleCardScanScreenState();
}

class _SingleCardScanScreenState extends State<SingleCardScanScreen> {
  File? _frontImage;
  File? _backImage;
  bool _isScanning = false;

  Future<void> _scanSide({required bool isFront}) async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    try {
      final images = await DocumentScannerHelper.scanCards(
        isBatch: false,
        pageLimit: 1,
      );
      if (images.isNotEmpty && mounted) {
        setState(() {
          if (isFront) {
            _frontImage = images.first;
          } else {
            _backImage = images.first;
          }
        });
      }
    } catch (e) {
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Card scanning is only supported on Android & iOS mobile devices.'
            : 'Unable to open scanner. Please try again.';
        Helpers.showSnackBar(context, msg, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _proceedToOcr() {
    final primary = _frontImage ?? _backImage;
    if (primary == null) {
      Helpers.showSnackBar(
        context,
        'Please scan at least one side of the business card.',
        isError: true,
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OcrProcessingScreen(
          cardImageFile: primary,
          backImageFile:
              (_frontImage != null && _backImage != null) ? _backImage : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAnyPhoto = _frontImage != null || _backImage != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text(
          'Scan Business Card',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Capture Front & Back (Optional)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Scan either side or both sides. Neither field is strictly required.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildSideCard(
                        title: 'Front Side',
                        subtitle: 'Tap to scan card front',
                        imageFile: _frontImage,
                        onScan: () => _scanSide(isFront: true),
                        onRemove: () => setState(() => _frontImage = null),
                      ),
                      const SizedBox(height: 14),
                      _buildSideCard(
                        title: 'Back Side (Optional)',
                        subtitle: 'Tap to scan card back',
                        imageFile: _backImage,
                        onScan: () => _scanSide(isFront: false),
                        onRemove: () => setState(() => _backImage = null),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: hasAnyPhoto ? _proceedToOcr : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandBlue,
                    disabledBackgroundColor: AppColors.border,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.document_scanner_outlined, size: 20),
                  label: const Text(
                    'Extract Contact Details',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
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

  Widget _buildSideCard({
    required String title,
    required String subtitle,
    required File? imageFile,
    required VoidCallback onScan,
    required VoidCallback onRemove,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: imageFile != null ? AppColors.brandBlue : AppColors.border,
          width: imageFile != null ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onScan,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.credit_card_outlined,
                        color: AppColors.brandBlue,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            imageFile != null ? 'Captured • Tap to retake' : subtitle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (imageFile != null)
                      IconButton(
                        onPressed: onRemove,
                        icon: const Icon(Icons.close_rounded, color: AppColors.error, size: 20),
                        tooltip: 'Remove',
                      )
                    else
                      const Icon(Icons.camera_alt_outlined, color: AppColors.brandBlue, size: 20),
                  ],
                ),
                if (imageFile != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      imageFile,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

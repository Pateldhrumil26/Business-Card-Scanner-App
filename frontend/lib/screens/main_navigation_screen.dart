import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/document_scanner_helper.dart';
import '../core/utils/helpers.dart';
import '../features/document_scanner/providers/document_provider.dart';
import '../features/document_scanner/screens/document_review_screen.dart';
import '../features/document_scanner/services/document_ocr_service.dart';
import '../features/qr_scanner/providers/qr_history_provider.dart';
import '../features/qr_scanner/screens/qr_scanner_screen.dart';
import '../widgets/pressable_scale.dart';
import '../widgets/whatsapp_icon.dart';
import 'contacts/contact_list_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'docs_qr/docs_qr_studio_screen.dart';
import 'profile/profile_screen.dart';
import 'scanner/batch_review_screen.dart';
import 'scanner/ocr_processing_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  // Tab positions: 0 = Home, 1 = Contacts, (2 = Center Scan FAB), 3 = Docs & QR, 4 = Profile
  late int _currentIndex;
  bool _isLaunchingScanner = false;
  final GlobalKey<DocsQrStudioScreenState> _docsQrKey =
      GlobalKey<DocsQrStudioScreenState>();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex == 2 ? 0 : widget.initialIndex;
  }

  void _onTabSelected(int index) {
    if (index == 2) {
      _openScanSheet();
      return;
    }
    if (_currentIndex != index) {
      setState(() => _currentIndex = index);
    }
  }

  void _openContactsTab() {
    setState(() => _currentIndex = 1);
  }

  Future<void> _launchQrScanner() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (mounted) {
      context.read<QrHistoryProvider>().refresh();
    }
  }

  void _openScanSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x730F172A),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick Scan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Select what you want to capture with AI',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Material(
                    color: AppColors.surfaceVariant,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => Navigator.of(ctx).pop(),
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          LucideIcons.x,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2x2 Visual Grid: Row 1 (Business Card + Batch Cards)
              Row(
                children: [
                  Expanded(
                    child: _buildQuickScanOption(
                      icon: LucideIcons.idCard,
                      iconBg: AppColors.blueTint,
                      iconColor: AppColors.brandBlue,
                      hoverColor: AppColors.blueTint,
                      title: 'Business Card',
                      subtitle: 'Front & back AI contact OCR',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _startNativeDocumentScan(isBatch: false);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildQuickScanOption(
                      icon: LucideIcons.layers,
                      iconBg: AppColors.purpleTint,
                      iconColor: AppColors.purple,
                      hoverColor: AppColors.purpleTint,
                      title: 'Batch Cards',
                      subtitle: 'Scan multiple cards in sequence',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _startNativeDocumentScan(isBatch: true);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2x2 Visual Grid: Row 2 (QR / Barcode + Document PDF)
              Row(
                children: [
                  Expanded(
                    child: _buildQuickScanOption(
                      icon: LucideIcons.qrCode,
                      iconBg: AppColors.greenTint,
                      iconColor: AppColors.green,
                      hoverColor: AppColors.greenTint,
                      title: 'QR / Barcode',
                      subtitle: 'vCard, Wi-Fi, UPI, URL & 1D/2D',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _launchQrScanner();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildQuickScanOption(
                      icon: LucideIcons.fileText,
                      iconBg: AppColors.amberTint,
                      iconColor: AppColors.amber,
                      hoverColor: AppColors.amberTint,
                      title: 'Document PDF',
                      subtitle: 'Invoices, notes & clean A4 PDF',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _startDocumentScan();
                      },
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

  Widget _buildQuickScanOption({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required Color hoverColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.96,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          hoverColor: hoverColor.withValues(alpha: 0.45),
          splashColor: hoverColor.withValues(alpha: 0.6),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startNativeDocumentScan({required bool isBatch}) async {
    if (_isLaunchingScanner) return;
    _isLaunchingScanner = true;
    try {
      final images = await DocumentScannerHelper.scanCards(
        isBatch: isBatch,
        pageLimit: isBatch ? 25 : 2,
      );

      if (images.isNotEmpty && mounted) {
        if (isBatch) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BatchReviewScreen(photos: images),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OcrProcessingScreen(
                cardImageFile: images.first,
                backImageFile: images.length > 1 ? images[1] : null,
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[Native Document Scanner Error]: $e');
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Card scanning is only supported on Android & iOS mobile devices.'
            : 'Unable to open scanner. Please try again.';
        Helpers.showSnackBar(context, msg, isError: true);
      }
    } finally {
      _isLaunchingScanner = false;
    }
  }

  Future<void> _startDocumentScan() async {
    if (_isLaunchingScanner) return;
    _isLaunchingScanner = true;
    try {
      final files = await DocumentScannerHelper.scanCards(
        isBatch: true,
        pageLimit: 20,
      );
      if (files.isEmpty || !mounted) return;
      final paths = files.map((f) => f.path).toList();
      final bytesList = <Uint8List>[];
      for (final f in files) {
        bytesList.add(await f.readAsBytes());
      }
      final texts = await DocumentOcrService.extractPagesText(paths);
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => DocumentReviewScreen(
            pageImages: bytesList,
            pageTexts: texts,
          ),
        ),
      );
      if (saved == true && mounted) {
        setState(() => _currentIndex = 3);
        _docsQrKey.currentState?.setSegment(0);
        context.read<DocumentProvider>().fetchDocuments();
      }
    } catch (e) {
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Document camera scanning is supported on Android & iOS mobile devices.'
            : 'Unable to open scanner. Please try again.';
        Helpers.showSnackBar(context, msg, isError: true);
      }
    } finally {
      _isLaunchingScanner = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Map _currentIndex (0, 1, 3, 4) into 4-item IndexedStack (0, 1, 2, 3)
    int stackIndex = 0;
    if (_currentIndex == 1) {
      stackIndex = 1;
    } else if (_currentIndex == 3) {
      stackIndex = 2;
    } else if (_currentIndex == 4) {
      stackIndex = 3;
    }

    final screens = [
      DashboardScreen(
        onStartScan: _openScanSheet,
        onScanCard: () => _startNativeDocumentScan(isBatch: false),
        onScanQr: _launchQrScanner,
        onScanDoc: _startDocumentScan,
        onOpenContacts: _openContactsTab,
      ),
      const ContactListScreen(),
      DocsQrStudioScreen(
        key: _docsQrKey,
        onScanDocument: _startDocumentScan,
        onScanQr: _launchQrScanner,
      ),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: ScreenEntryAnimation(
        animationKey: ValueKey<int>(stackIndex),
        child: IndexedStack(
          index: stackIndex,
          children: screens,
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _buildNavItem(
                  index: 0,
                  icon: LucideIcons.house,
                  label: 'Home',
                ),
                _buildNavItem(
                  index: 1,
                  icon: LucideIcons.idCard,
                  label: 'Contacts',
                ),
                // Elevated Center Scan FAB (56x56, 4px white ring, ~22px protrusion)
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned(
                        top: -22,
                        child: PressableScale(
                          onTap: _openScanSheet,
                          pressedScale: 0.94,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: AppColors.fabGradient,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.brandBlue.withValues(alpha: 0.46),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.scanLine,
                              color: Colors.white,
                              size: 23,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        child: GestureDetector(
                          onTap: _openScanSheet,
                          child: const Text(
                            'Scan',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.brandBlue,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildNavItem(
                  index: 3,
                  icon: LucideIcons.fileText,
                  label: 'Docs & QR',
                ),
                _buildNavItem(
                  index: 4,
                  icon: LucideIcons.userRound,
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? AppColors.brandBlue : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: () => _onTabSelected(index),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.06),
        highlightColor: Colors.transparent,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: color,
            height: 1.0,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/document_scanner_helper.dart';
import '../core/utils/helpers.dart';
import '../features/document_scanner/screens/document_review_screen.dart';
import '../features/document_scanner/services/document_ocr_service.dart';
import '../features/qr_scanner/screens/qr_dashboard_screen.dart';
import '../features/qr_scanner/screens/qr_scanner_screen.dart';
import 'contacts/contact_list_screen.dart';
import 'dashboard/dashboard_screen.dart';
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
  late int _currentIndex;
  bool _isLaunchingScanner = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _onTabSelected(int index) {
    if (index == 2) {
      _openScanSheet();
    } else {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  void _openScanSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose Scan Mode',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.credit_card_outlined, color: AppColors.brandBlue),
                title: const Text('Scan Business Card', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Single card with front & back OCR + AI'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startNativeDocumentScan(isBatch: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined, color: AppColors.accent),
                title: const Text('Batch Scan Cards', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Scan multiple business cards at once'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startNativeDocumentScan(isBatch: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.success),
                title: const Text('Scan QR / Barcode', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('vCard, Wi-Fi, UPI, URL, Event & 1D/2D barcodes'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const QrScannerScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.document_scanner_outlined, color: AppColors.warning),
                title: const Text('Scan Document (AI & PDF)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Invoices, bills, receipts, letters & PDF export'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startDocumentScan();
                },
              ),
            ],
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
        pageLimit: isBatch ? 25 : 1,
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
              builder: (_) => OcrProcessingScreen(cardImageFile: images.first),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[Native Document Scanner Error]: $e');
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        Helpers.showSnackBar(context, 'Document scanner error: $e', isError: true);
      }
    } finally {
      _isLaunchingScanner = false;
    }
  }

  Future<void> _startDocumentScan() async {
    if (_isLaunchingScanner) return;
    _isLaunchingScanner = true;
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
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        Helpers.showSnackBar(context, 'Document scanner error: $e', isError: true);
      }
    } finally {
      _isLaunchingScanner = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      const DashboardScreen(),
      const ContactListScreen(),
      const SizedBox.shrink(), // Central Scan modal trigger
      const QrDashboardScreen(),
      const ProfileScreen(),
    ];

    int stackIndex = _currentIndex;
    if (stackIndex == 2) stackIndex = 0;

    return Scaffold(
      body: IndexedStack(
        index: stackIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabSelected,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Home',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.contacts_outlined),
              activeIcon: Icon(Icons.contacts),
              label: 'Business Cards',
            ),
            BottomNavigationBarItem(
              icon: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.brandBlue.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              label: 'Scan',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.qr_code_2_rounded),
              activeIcon: Icon(Icons.qr_code_2),
              label: 'QR Studio',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

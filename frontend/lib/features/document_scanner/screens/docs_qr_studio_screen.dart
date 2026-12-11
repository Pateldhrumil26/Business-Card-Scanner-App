import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/document_scanner/models/document_model.dart';
import 'package:frontend/features/document_scanner/providers/document_provider.dart';
import 'package:frontend/features/document_scanner/screens/document_pdf_preview_screen.dart';
import 'package:frontend/features/qr_scanner/models/qr_scan_model.dart';
import 'package:frontend/features/qr_scanner/providers/qr_history_provider.dart';
import 'package:frontend/features/qr_scanner/screens/qr_details_screen.dart';
import 'package:frontend/features/qr_scanner/screens/qr_scanner_screen.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/shared/animations/screen_entry_animation.dart';

class DocsQrStudioScreen extends StatefulWidget {
  final int initialSegment; // 0 = Documents, 1 = QR History
  final VoidCallback? onScanDocument;
  final VoidCallback? onScanQr;

  const DocsQrStudioScreen({
    super.key,
    this.initialSegment = 0,
    this.onScanDocument,
    this.onScanQr,
  });

  @override
  State<DocsQrStudioScreen> createState() => DocsQrStudioScreenState();
}

class DocsQrStudioScreenState extends State<DocsQrStudioScreen> {
  late int _segment; // 0 = docs, 1 = qr
  final TextEditingController _docSearchCtrl = TextEditingController();
  final TextEditingController _qrSearchCtrl = TextEditingController();
  final ScrollController _qrScrollCtrl = ScrollController();
  String _docQuery = '';
  String _qrQuery = '';

  static const List<(String, String)> _qrCategories = [
    ('all', 'All'),
    ('payment_upi', 'UPI'),
    ('wifi', 'Wi-Fi'),
    ('url', 'URL'),
    ('contact', 'vCard'),
    ('event_badge', 'Event'),
    ('text', 'Text'),
  ];

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DocumentProvider>().fetchDocuments();
      context.read<QrHistoryProvider>().refresh();
    });
    _qrScrollCtrl.addListener(() {
      if (_qrScrollCtrl.position.pixels >=
          _qrScrollCtrl.position.maxScrollExtent - 200) {
        context.read<QrHistoryProvider>().loadMore();
      }
    });
  }

  void setSegment(int index) {
    if (mounted && _segment != index) {
      setState(() => _segment = index);
    }
  }

  @override
  void dispose() {
    _docSearchCtrl.dispose();
    _qrSearchCtrl.dispose();
    _qrScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQrScanner() async {
    if (widget.onScanQr != null) {
      widget.onScanQr!();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (mounted) {
      context.read<QrHistoryProvider>().refresh();
    }
  }

  Future<void> _confirmDeleteDoc(DocumentModel doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text('Remove "${doc.documentName}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<DocumentProvider>().deleteDocument(doc);
      if (mounted) {
        Helpers.showSnackBar(context, 'Document deleted', isSuccess: true);
      }
    }
  }

  (Color, Color) _docCategoryBadgeColors(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('note')) {
      return (AppColors.greenTint, AppColors.green);
    } else if (lower.contains('invoice') || lower.contains('receipt')) {
      return (AppColors.amberTint, AppColors.amber);
    } else if (lower.contains('agreement') || lower.contains('letter')) {
      return (AppColors.purpleTint, AppColors.purple);
    }
    return (AppColors.blueTint, AppColors.accent);
  }

  (String, Color, Color) _qrBadgeStyle(String cat) {
    switch (cat) {
      case 'payment_upi':
        return ('UPI Payment', AppColors.greenTint, AppColors.green);
      case 'wifi':
        return ('Wi-Fi Network', AppColors.purpleTint, AppColors.purple);
      case 'url':
        return ('Website URL', AppColors.blueTint, AppColors.accent);
      case 'contact':
        return ('Contact vCard', AppColors.amberTint, AppColors.amber);
      case 'event_badge':
        return ('Event Badge', AppColors.amberTint, AppColors.amber);
      case 'product':
        return ('Product Barcode', AppColors.blueTint, AppColors.accent);
      default:
        return ('Text / Code', AppColors.surfaceVariant, AppColors.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final docProvider = context.watch<DocumentProvider>();
    final qrProvider = context.watch<QrHistoryProvider>();

    final docs = docProvider.documents.where((d) {
      if (_docQuery.isEmpty) return true;
      final q = _docQuery.toLowerCase();
      return d.documentName.toLowerCase().contains(q) ||
          d.category.toLowerCase().contains(q) ||
          d.summary.toLowerCase().contains(q) ||
          d.extractedText.toLowerCase().contains(q);
    }).toList();

    final qrScans = qrProvider.scans.where((s) {
      if (_qrQuery.isEmpty) return true;
      final q = _qrQuery.toLowerCase();
      return s.title.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q) ||
          s.rawValue.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        toolbarHeight: 66,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Docs & QR Studio',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'AI PDF library & barcode history',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: PressableScale(
                onTap: () {
                  if (_segment == 0) {
                    if (widget.onScanDocument != null) {
                      widget.onScanDocument!();
                    }
                  } else {
                    _openQrScanner();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Text(
                    _segment == 0 ? '+ New AI Scan' : '+ Scan QR',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Segmented Pill Control
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSegmentBtn(
                      index: 0,
                      label: 'Documents (${docProvider.documents.length})',
                    ),
                  ),
                  Expanded(
                    child: _buildSegmentBtn(
                      index: 1,
                      label: 'QR History (${qrProvider.scans.length})',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Active Segment Body
          Expanded(
            child: ScreenEntryAnimation(
              animationKey: ValueKey<int>(_segment),
              child: _segment == 0
                  ? _buildDocumentsSegment(docProvider, docs)
                  : _buildQrHistorySegment(qrProvider, qrScans),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentBtn({required int index, required String label}) {
    final selected = _segment == index;
    return GestureDetector(
      onTap: () => setState(() => _segment = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected ? AppColors.cardShadow : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentsSegment(
    DocumentProvider provider,
    List<DocumentModel> docs,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildSearchField(
            controller: _docSearchCtrl,
            hint: 'Search PDFs by title, category, or OCR text...',
            onChanged: (v) => setState(() => _docQuery = v.trim()),
            onClear: () {
              _docSearchCtrl.clear();
              setState(() => _docQuery = '');
              provider.fetchDocuments(searchQuery: '');
            },
            onSubmitted: (v) => provider.fetchDocuments(searchQuery: v.trim()),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: provider.isLoading && provider.documents.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : docs.isEmpty
                  ? _buildEmptyState(
                      icon: LucideIcons.fileText,
                      iconBg: AppColors.amberTint,
                      iconColor: AppColors.amber,
                      title: _docQuery.isNotEmpty
                          ? 'No matching documents'
                          : 'No AI documents saved yet',
                      subtitle: _docQuery.isNotEmpty
                          ? 'Try a different keyword or category.'
                          : 'Scan invoices, letters, or handwritten notes into clean A4 PDFs.',
                      actionLabel: widget.onScanDocument != null ? 'Scan Document PDF' : null,
                      onAction: widget.onScanDocument,
                    )
                  : RefreshIndicator(
                      onRefresh: () => provider.fetchDocuments(),
                      color: AppColors.brandBlue,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                        itemCount: docs.length,
                        itemBuilder: (_, idx) => _buildDocumentCard(docs[idx]),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildDocumentCard(DocumentModel doc) {
    final (badgeBg, badgeFg) = _docCategoryBadgeColors(doc.category);
    final summaryText = doc.summary.trim().isNotEmpty
        ? doc.summary.trim()
        : (doc.extractedText.trim().isNotEmpty
            ? doc.extractedText.trim().replaceAll('\n', ' ')
            : 'Clean A4 PDF document ready to view and export.');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DocumentPdfPreviewScreen(document: doc),
              ),
            );
            if (mounted) {
              context.read<DocumentProvider>().fetchDocuments();
            }
          },
          onLongPress: () => _confirmDeleteDoc(doc),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: AppColors.amberTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    LucideIcons.fileText,
                    color: AppColors.amber,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.documentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              doc.category,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: badgeFg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${doc.pageCount} ${doc.pageCount == 1 ? 'page' : 'pages'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        summaryText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 17,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrHistorySegment(
    QrHistoryProvider provider,
    List<QrScanModel> scans,
  ) {
    return Column(
      children: [
        // Live QR & Barcode Scanner Launch Card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    LucideIcons.qrCode,
                    color: AppColors.green,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'QR & Barcode Scanner',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'vCard, Wi-Fi, UPI, URL & 1D/2D',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PressableScale(
                  onTap: _openQrScanner,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Launch',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Search QR History
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildSearchField(
            controller: _qrSearchCtrl,
            hint: 'Search scanned QR codes...',
            onChanged: (v) => setState(() => _qrQuery = v.trim()),
            onClear: () {
              _qrSearchCtrl.clear();
              setState(() => _qrQuery = '');
              provider.refresh(searchQuery: '');
            },
            onSubmitted: (v) => provider.refresh(searchQuery: v.trim()),
          ),
        ),
        const SizedBox(height: 10),

        // Category Filter Chips
        SizedBox(
          height: 34,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _qrCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (_, idx) {
              final (key, label) = _qrCategories[idx];
              final selected = provider.selectedCategory == key;
              return GestureDetector(
                onTap: () => provider.refresh(category: key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.brandBlue : AppColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? AppColors.brandBlue : AppColors.border,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // Scanned QR List
        Expanded(
          child: provider.isLoading && provider.scans.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : scans.isEmpty
                  ? _buildEmptyState(
                      icon: LucideIcons.qrCode,
                      iconBg: AppColors.greenTint,
                      iconColor: AppColors.green,
                      title: _qrQuery.isNotEmpty
                          ? 'No matching QR scans'
                          : 'No scanned QR codes yet',
                      subtitle:
                          'Launch the QR & Barcode camera to scan URLs, UPI, Wi-Fi, or vCards.',
                      actionLabel: 'Launch QR Scanner',
                      onAction: _openQrScanner,
                    )
                  : RefreshIndicator(
                      onRefresh: () => provider.refresh(),
                      color: AppColors.brandBlue,
                      child: ListView.builder(
                        controller: _qrScrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                        itemCount: scans.length + (provider.isLoading ? 1 : 0),
                        itemBuilder: (_, idx) {
                          if (idx >= scans.length) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          return _buildQrHistoryCard(scans[idx], provider);
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildQrHistoryCard(QrScanModel scan, QrHistoryProvider provider) {
    final (typeLabel, badgeBg, badgeFg) = _qrBadgeStyle(scan.category);
    final timeStr = DateFormat('dd MMM, hh:mm a').format(scan.createdAt.toLocal());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => QrDetailsScreen(
                  rawValue: scan.rawValue,
                  barcodeFormat: scan.barcodeFormat,
                  extraction: scan.toExtraction(),
                ),
              ),
            );
          },
          onLongPress: () async {
            await provider.deleteScan(scan.id);
            if (mounted) {
              Helpers.showSnackBar(context, 'QR record removed', isSuccess: true);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              typeLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: badgeFg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              timeStr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        scan.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        scan.rawValue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontFamily: 'monospace',
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: scan.rawValue));
                      Helpers.showSnackBar(
                        context,
                        'QR payload copied!',
                        isSuccess: true,
                      );
                    },
                    borderRadius: BorderRadius.circular(11),
                    child: const SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(
                        LucideIcons.copy,
                        size: 15,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
    required VoidCallback onClear,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 17,
            color: AppColors.textMuted,
          ),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(LucideIcons.x, size: 16, color: AppColors.textMuted),
                  onPressed: onClear,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              PressableScale(
                onTap: onAction,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

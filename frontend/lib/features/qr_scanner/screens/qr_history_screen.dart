import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/features/qr_scanner/providers/qr_history_provider.dart';
import 'package:frontend/features/qr_scanner/screens/qr_details_screen.dart';

class QrHistoryScreen extends StatefulWidget {
  const QrHistoryScreen({super.key});

  @override
  State<QrHistoryScreen> createState() => _QrHistoryScreenState();
}

class _QrHistoryScreenState extends State<QrHistoryScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  static const _categories = [
    ('all', 'All'),
    ('contact', 'Contact'),
    ('url', 'URL'),
    ('wifi', 'Wi-Fi'),
    ('payment_upi', 'UPI'),
    ('product', 'Product'),
    ('event_badge', 'Event'),
    ('text', 'Text'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<QrHistoryProvider>(context, listen: false).refresh();
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        Provider.of<QrHistoryProvider>(context, listen: false).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  IconData _iconForCategory(String cat) {
    switch (cat) {
      case 'contact':
        return Icons.person_outline;
      case 'url':
        return Icons.language_rounded;
      case 'wifi':
        return Icons.wifi_rounded;
      case 'payment_upi':
        return Icons.currency_rupee_rounded;
      case 'product':
        return Icons.inventory_2_outlined;
      case 'event_badge':
        return Icons.event_available_outlined;
      default:
        return Icons.qr_code_2_rounded;
    }
  }

  Future<void> _confirmClearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Scan History?'),
        content: const Text('This will permanently delete all your saved QR & barcode scans.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await Provider.of<QrHistoryProvider>(context, listen: false).clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QrHistoryProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('QR Scan History'),
        actions: [
          if (provider.scans.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear All',
              onPressed: _confirmClearAll,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search scanned codes...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          provider.refresh(searchQuery: '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onSubmitted: (val) => provider.refresh(searchQuery: val),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final (key, label) = _categories[idx];
                final selected = provider.selectedCategory == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => provider.refresh(category: key),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: provider.scans.isEmpty && !provider.isLoading
                ? const Center(
                    child: Text(
                      'No scanned QR codes found.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => provider.refresh(),
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: provider.scans.length + (provider.isLoading ? 1 : 0),
                      itemBuilder: (_, idx) {
                        if (idx >= provider.scans.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final scan = provider.scans[idx];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.brandBlue.withValues(alpha: 0.12),
                              child: Icon(
                                _iconForCategory(scan.category),
                                color: AppColors.brandBlue,
                              ),
                            ),
                            title: Text(
                              scan.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${scan.subtitle.isNotEmpty ? '${scan.subtitle} • ' : ''}${DateFormat('dd MMM, hh:mm a').format(scan.createdAt.toLocal())}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              onPressed: () => provider.deleteScan(scan.id),
                            ),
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
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

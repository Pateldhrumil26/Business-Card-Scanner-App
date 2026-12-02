import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/admin_models.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/empty_state.dart';
import 'admin_card_detail_screen.dart';
import 'widgets/admin_shared_widgets.dart';

class AdminScannedCardsScreen extends StatefulWidget {
  const AdminScannedCardsScreen({super.key});

  @override
  State<AdminScannedCardsScreen> createState() => _AdminScannedCardsScreenState();
}

class _AdminScannedCardsScreenState extends State<AdminScannedCardsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      adminProvider.fetchAllUsersDropdown();
      adminProvider.resetCardFilters();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange(AdminProvider adminProvider) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2022),
      lastDate: DateTime(now.year + 1),
      initialDateRange: adminProvider.cardCustomDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null) {
      adminProvider.setCardDateFilter(AdminDateRangePreset.custom, customRange: picked);
    }
  }

  void _openMobileFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filter Scanned Cards',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const Divider(color: AppColors.border),
              const SizedBox(height: 8),
              _buildFilterControls(
                Provider.of<AdminProvider>(ctx),
                onClose: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = Provider.of<AdminProvider>(context);
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Scanned Cards (${adminProvider.totalCardsCount})'),
        actions: [
          IconButton(
            icon: Icon(
              adminProvider.sortDescending ? Icons.arrow_downward : Icons.arrow_upward,
            ),
            tooltip: adminProvider.sortDescending
                ? 'Sorted: Newest First'
                : 'Sorted: Oldest First',
            onPressed: () => adminProvider.toggleCardSortOrder(),
          ),
          if (!isWide)
            IconButton(
              icon: const Icon(Icons.tune_rounded),
              tooltip: 'Filters',
              onPressed: () => _openMobileFilterSheet(context),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Cards',
            onPressed: () => adminProvider.fetchScannedCards(refresh: true),
          ),
        ],
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Side Filter Panel for Desktop / Tablet layouts
          if (isWide)
            Container(
              width: 290,
              height: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(right: BorderSide(color: AppColors.border)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFilterControls(adminProvider),
                  ],
                ),
              ),
            ),

          // Main Content Area
          Expanded(
            child: Column(
              children: [
                // Search Bar + Quick Active Filter Summary
                Container(
                  color: AppColors.surface,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onSubmitted: (val) => adminProvider.setCardSearch(val),
                        onChanged: (val) {
                          if (val.isEmpty) adminProvider.setCardSearch('');
                        },
                        decoration: InputDecoration(
                          hintText: 'Search person, company, phone, or user...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    adminProvider.setCardSearch('');
                                  },
                                )
                              : null,
                        ),
                      ),
                      if (!isWide) ...[
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ActionChip(
                                avatar: const Icon(Icons.tune, size: 15),
                                label: const Text('Filters', style: TextStyle(fontSize: 12)),
                                onPressed: () => _openMobileFilterSheet(context),
                              ),
                              const SizedBox(width: 6),
                              ...AdminDateRangePreset.values
                                  .where((p) => p != AdminDateRangePreset.custom)
                                  .map((preset) {
                                final selected = adminProvider.cardDatePreset == preset;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                                    selected: selected,
                                    onSelected: (_) => adminProvider.setCardDateFilter(preset),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                // Cards List
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => adminProvider.fetchScannedCards(refresh: true),
                    child: adminProvider.isLoadingCards && adminProvider.cards.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: AdminLoadingSkeleton(itemCount: 5, height: 112),
                          )
                        : adminProvider.cards.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 60),
                                  EmptyState(
                                    icon: Icons.credit_card_off_outlined,
                                    title: 'No Scanned Cards Found',
                                    subtitle:
                                        'Try changing your date range, user, or status filters.',
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: adminProvider.cards.length +
                                    (adminProvider.hasMoreCards ? 1 : 0),
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  if (index == adminProvider.cards.length) {
                                    return Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        child: OutlinedButton(
                                          onPressed: adminProvider.isLoadingCards
                                              ? null
                                              : () => adminProvider.fetchScannedCards(
                                                  loadMore: true),
                                          child: adminProvider.isLoadingCards
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child: CircularProgressIndicator(
                                                      strokeWidth: 2),
                                                )
                                              : Text(
                                                  'Load More (${adminProvider.cards.length} of ${adminProvider.totalCardsCount})',
                                                ),
                                        ),
                                      ),
                                    );
                                  }

                                  final card = adminProvider.cards[index];
                                  return AdminScannedCardTile(
                                    item: card,
                                    showOwner: true,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => AdminCardDetailScreen(item: card),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterControls(AdminProvider adminProvider, {VoidCallback? onClose}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // User Filter Dropdown
        const Text(
          'Filter by User',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          value: adminProvider.selectedUserId,
          isExpanded: true,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('All Users'),
            ),
            ...adminProvider.allUsersDropdown.map((u) => DropdownMenuItem<String?>(
                  value: u.id,
                  child: Text(
                    u.name.isNotEmpty ? '${u.name} (${u.email})' : u.email,
                    overflow: TextOverflow.ellipsis,
                  ),
                )),
          ],
          onChanged: (val) => adminProvider.setCardUserFilter(val),
        ),
        const SizedBox(height: 16),

        // Date Range Filter
        const Text(
          'Date Range',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: AdminDateRangePreset.values.map((preset) {
            final selected = adminProvider.cardDatePreset == preset;
            return ChoiceChip(
              label: Text(preset.label, style: const TextStyle(fontSize: 12)),
              selected: selected,
              onSelected: (_) {
                if (preset == AdminDateRangePreset.custom) {
                  _pickCustomDateRange(adminProvider);
                } else {
                  adminProvider.setCardDateFilter(preset);
                }
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Scan Status Filter
        const Text(
          'Scan Status',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['all', 'completed', 'processing', 'failed'].map((status) {
            final selected = adminProvider.cardStatusFilter == status;
            final label = status == 'all'
                ? 'All'
                : '${status[0].toUpperCase()}${status.substring(1)}';
            return FilterChip(
              label: Text(label, style: const TextStyle(fontSize: 12)),
              selected: selected,
              onSelected: (_) => adminProvider.setCardStatusFilter(status),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Sort Order
        const Text(
          'Sort by Scan Date',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Newest First', style: TextStyle(fontSize: 12)),
              selected: adminProvider.sortDescending,
              onSelected: (sel) {
                if (!adminProvider.sortDescending) adminProvider.toggleCardSortOrder();
              },
            ),
            ChoiceChip(
              label: const Text('Oldest First', style: TextStyle(fontSize: 12)),
              selected: !adminProvider.sortDescending,
              onSelected: (sel) {
                if (adminProvider.sortDescending) adminProvider.toggleCardSortOrder();
              },
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Reset & Apply Actions
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  _searchController.clear();
                  adminProvider.resetCardFilters();
                  onClose?.call();
                },
                child: const Text('Reset Filters'),
              ),
            ),
            if (onClose != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: onClose,
                  child: const Text('Done'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

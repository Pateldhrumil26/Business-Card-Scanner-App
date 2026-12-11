import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/csv_export_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/admin/models/admin_models.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/shared/widgets/empty_state.dart';
import 'package:frontend/features/admin/screens/admin_card_detail_screen.dart';
import 'package:frontend/features/admin/widgets/admin_shared_widgets.dart';

class AdminUserDetailsScreen extends StatefulWidget {
  final String userId;
  final AdminUserSummary? initialUser;

  const AdminUserDetailsScreen({
    super.key,
    required this.userId,
    this.initialUser,
  });

  @override
  State<AdminUserDetailsScreen> createState() => _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends State<AdminUserDetailsScreen> {
  AdminUserSummary? _userSummary;
  bool _isLoadingUser = true;
  bool _isExporting = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _userSummary = widget.initialUser;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUserDetails();
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      adminProvider.resetCardFilters(keepSelectedUser: true, fetch: false);
      adminProvider.fetchScannedCards(refresh: true, overrideUserId: widget.userId);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUserDetails() async {
    setState(() => _isLoadingUser = true);
    try {
      final client = SupabaseConfig.client;
      final results = await Future.wait<dynamic>([
        client.from('profiles').select().eq('id', widget.userId).single(),
        client.from('business_cards').select('id').eq('user_id', widget.userId),
        client.from('contacts').select('id').eq('user_id', widget.userId),
      ]);

      final profile = Map<String, dynamic>.from(results[0] as Map);
      final cardsList = results[1] as List;
      final contactsList = results[2] as List;

      if (mounted) {
        setState(() {
          _userSummary = AdminUserSummary.fromJson({
            ...profile,
            'totalCards': cardsList.length,
            'totalContacts': contactsList.length,
          });
          _isLoadingUser = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingUser = false);
      }
    }
  }

  Future<void> _showEditUserDialog() async {
    final u = _userSummary;
    if (u == null) return;

    final nameCtrl = TextEditingController(text: u.name);
    final mobileCtrl = TextEditingController(text: u.mobile);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit User Profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: mobileCtrl,
                decoration: const InputDecoration(labelText: 'Mobile Number'),
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      final err = await adminProvider.updateUser(
        userId: u.id,
        name: nameCtrl.text,
        mobile: mobileCtrl.text,
      );
      if (!mounted) return;
      if (err == null) {
        Helpers.showSnackBar(context, 'User profile updated', isSuccess: true);
        _loadUserDetails();
      } else {
        Helpers.showSnackBar(context, err, isError: true);
      }
    }
  }

  Future<void> _toggleStatus() async {
    final u = _userSummary;
    if (u == null) return;
    final nextActive = !u.isActive;
    final adminProvider = Provider.of<AdminProvider>(context, listen: false);
    final err = await adminProvider.toggleUserStatus(userId: u.id, isActive: nextActive);
    if (!mounted) return;
    if (err == null) {
      Helpers.showSnackBar(
        context,
        nextActive ? 'User activated' : 'User deactivated',
        isSuccess: true,
      );
      _loadUserDetails();
    } else {
      Helpers.showSnackBar(context, err, isError: true);
    }
  }

  Future<void> _exportUserExcel() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      final userContacts =
          await adminProvider.fetchAllContactsForExport(userId: widget.userId);
      if (!mounted) return;
      if (userContacts.isEmpty) {
        Helpers.showSnackBar(context, 'No contacts to export', isError: true);
        return;
      }
      final msg = await CsvExportHelper.exportContactsToCsv(userContacts);
      if (mounted) {
        Helpers.showSnackBar(context, msg, isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Export failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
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

  void _openUserCardsFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final provider = Provider.of<AdminProvider>(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 10),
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
                  final selected = provider.cardDatePreset == preset;
                  return ChoiceChip(
                    label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) {
                      if (preset == AdminDateRangePreset.custom) {
                        _pickCustomDateRange(provider);
                      } else {
                        provider.setCardDateFilter(preset);
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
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
                  final selected = provider.cardStatusFilter == status;
                  final label = status == 'all'
                      ? 'All'
                      : '${status[0].toUpperCase()}${status.substring(1)}';
                  return FilterChip(
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) => provider.setCardStatusFilter(status),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        provider.resetCardFilters(keepSelectedUser: true);
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Reset Filters'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = Provider.of<AdminProvider>(context);
    final u = _userSummary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(u?.name.isNotEmpty == true ? 'User: ${u!.name}' : 'User Details'),
        actions: [
          IconButton(
            icon: _isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            tooltip: 'Export Excel',
            onPressed: _isExporting ? null : _exportUserExcel,
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Filter Cards',
            onPressed: () => _openUserCardsFilterSheet(context),
          ),
          if (u != null) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit User Profile',
              onPressed: _showEditUserDialog,
            ),
            IconButton(
              icon: Icon(
                u.isActive ? Icons.block_outlined : Icons.check_circle_outline,
                color: u.isActive ? AppColors.error : AppColors.success,
              ),
              tooltip: u.isActive ? 'Deactivate User' : 'Activate User',
              onPressed: _toggleStatus,
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadUserDetails();
          await adminProvider.fetchScannedCards(refresh: true, overrideUserId: widget.userId);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Clean User Summary Card
              if (_isLoadingUser && u == null)
                const AdminLoadingSkeleton(itemCount: 1, height: 84)
              else if (u != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.name.isNotEmpty ? u.name : 'Unnamed User',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              u.email,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AdminStatusBadge.userStatus(u.isActive),
                          const SizedBox(height: 4),
                          AdminStatusBadge.role(u.role),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),

              // Scanned Cards Section Header + Count + Sort
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Scanned Business Cards (${adminProvider.totalCardsCount})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        onPressed: () => adminProvider.toggleCardSortOrder(),
                        icon: Icon(
                          adminProvider.sortDescending
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                          size: 16,
                        ),
                        label: Text(
                          adminProvider.sortDescending ? 'Newest' : 'Oldest',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.tune_rounded, size: 20),
                        tooltip: 'Filter Cards',
                        onPressed: () => _openUserCardsFilterSheet(context),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Clean Search Field Only
              TextField(
                controller: _searchController,
                onSubmitted: (val) => adminProvider.setCardSearch(val),
                onChanged: (val) {
                  if (val.isEmpty) adminProvider.setCardSearch('');
                },
                decoration: InputDecoration(
                  hintText: 'Search person, company, phone, email...',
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
              const SizedBox(height: 14),

              // User's Scanned Cards List
              if (adminProvider.isLoadingCards && adminProvider.cards.isEmpty)
                const AdminLoadingSkeleton(itemCount: 4, height: 110)
              else if (adminProvider.cards.isEmpty)
                const EmptyState(
                  icon: Icons.credit_card_off_outlined,
                  title: 'No Scanned Cards Found',
                  subtitle: 'No business cards match the selected filters for this user.',
                )
              else ...[
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: adminProvider.cards.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final card = adminProvider.cards[index];
                    return AdminScannedCardTile(
                      item: card,
                      showOwner: false,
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
                if (adminProvider.hasMoreCards) ...[
                  const SizedBox(height: 14),
                  Center(
                    child: OutlinedButton(
                      onPressed: adminProvider.isLoadingCards
                          ? null
                          : () => adminProvider.fetchScannedCards(loadMore: true),
                      child: adminProvider.isLoadingCards
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              'Load More (${adminProvider.cards.length} of ${adminProvider.totalCardsCount})',
                            ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

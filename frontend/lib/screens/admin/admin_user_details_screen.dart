import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/helpers.dart';
import '../../models/admin_models.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/empty_state.dart';
import 'admin_card_detail_screen.dart';
import 'widgets/admin_shared_widgets.dart';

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
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _userSummary = widget.initialUser;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUserDetails();
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      adminProvider.resetCardFilters(keepSelectedUser: true);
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

  @override
  Widget build(BuildContext context) {
    final adminProvider = Provider.of<AdminProvider>(context);
    final u = _userSummary;
    final regDate = u?.createdAt != null
        ? DateFormat('dd MMM yyyy').format(u!.createdAt!.toLocal())
        : '—';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(u?.name.isNotEmpty == true ? 'User: ${u!.name}' : 'User Details'),
        actions: [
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
              // User Summary Card
              if (_isLoadingUser && u == null)
                const AdminLoadingSkeleton(itemCount: 1, height: 140)
              else if (u != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: AppColors.border),
                      ),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _userMetric('User ID', u.id),
                          if (u.mobile.isNotEmpty) _userMetric('Mobile', u.mobile),
                          _userMetric('Scanned Cards', '${u.totalCards}'),
                          _userMetric('Total Contacts', '${u.totalContacts}'),
                          _userMetric('Registered', regDate),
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
                ],
              ),
              const SizedBox(height: 8),

              // Search Field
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
              const SizedBox(height: 10),

              // Date Range Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...AdminDateRangePreset.values.map((preset) {
                      final selected = adminProvider.cardDatePreset == preset;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                          selected: selected,
                          onSelected: (_) {
                            if (preset == AdminDateRangePreset.custom) {
                              _pickCustomDateRange(adminProvider);
                            } else {
                              adminProvider.setCardDateFilter(preset);
                            }
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Status Filter + Reset Row
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['all', 'completed', 'processing', 'failed'].map((status) {
                          final selected = adminProvider.cardStatusFilter == status;
                          final label = status == 'all'
                              ? 'All Status'
                              : '${status[0].toUpperCase()}${status.substring(1)}';
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(label, style: const TextStyle(fontSize: 12)),
                              selected: selected,
                              onSelected: (_) => adminProvider.setCardStatusFilter(status),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      adminProvider.resetCardFilters(keepSelectedUser: true);
                    },
                    child: const Text('Reset', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 10),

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

  Widget _userMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

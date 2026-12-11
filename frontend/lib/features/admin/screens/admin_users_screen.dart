import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/admin/models/admin_models.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/shared/widgets/empty_state.dart';
import 'package:frontend/features/admin/screens/admin_user_details_screen.dart';
import 'package:frontend/features/admin/widgets/admin_shared_widgets.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<AdminProvider>(context, listen: false).fetchUsers(refresh: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _generateTempPassword([int length = 6]) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
    final rand = Random.secure();
    return List.generate(length, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  Future<void> _showCreateUserDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    final geminiKeyCtrl = TextEditingController();
    final passwordCtrl = TextEditingController(text: _generateTempPassword(6));
    final formKey = GlobalKey<FormState>();
    bool obscure = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          title: const Text('Create New User'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      prefixIcon: Icon(Icons.person_outline, size: 18),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email Address *',
                      prefixIcon: Icon(Icons.email_outlined, size: 18),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Email is required';
                      if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: mobileCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number',
                      prefixIcon: Icon(Icons.phone_outlined, size: 18),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: geminiKeyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Gemini API Key',
                      hintText: 'AIza...',
                      prefixIcon: Icon(Icons.vpn_key_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      labelText: 'Temporary Password (6 chars) *',
                      prefixIcon: const Icon(Icons.lock_outline, size: 18),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.refresh, size: 18),
                            tooltip: 'Generate 6-char password',
                            onPressed: () {
                              passwordCtrl.text = _generateTempPassword(6);
                            },
                          ),
                          IconButton(
                            icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, size: 18),
                            onPressed: () => setDialogState(() => obscure = !obscure),
                          ),
                        ],
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.length < 6) ? 'Minimum 6 characters required' : null,
                  ),
                ],
              ),
            ),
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
              child: const Text('Create User'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      final err = await adminProvider.createUser(
        name: nameCtrl.text,
        email: emailCtrl.text,
        mobile: mobileCtrl.text,
        password: passwordCtrl.text,
        geminiApiKey: geminiKeyCtrl.text,
      );
      if (!mounted) return;
      if (err == null) {
        final msg = adminProvider.lastCreateEmailSent
            ? 'User created & login credentials emailed to ${emailCtrl.text.trim()}.'
            : 'User created, but email failed (${adminProvider.lastCreateEmailError ?? "SMTP not active"}). Share password manually.';
        Helpers.showSnackBar(
          context,
          msg,
          isSuccess: adminProvider.lastCreateEmailSent,
        );
      } else {
        Helpers.showSnackBar(context, err, isError: true);
      }
    }
  }

  Future<void> _showResendCredentialsDialog(AdminUserSummary user) async {
    final passwordCtrl = TextEditingController(text: _generateTempPassword(6));
    final formKey = GlobalKey<FormState>();
    bool obscure = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          title: const Text('Resend Login Email'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Send a new temporary password to ${user.email}:',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passwordCtrl,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: 'New Temporary Password (6 chars) *',
                        prefixIcon: const Icon(Icons.lock_outline, size: 18),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.refresh, size: 18),
                              tooltip: 'Generate 6-char password',
                              onPressed: () {
                                passwordCtrl.text = _generateTempPassword(6);
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                obscure ? Icons.visibility_off : Icons.visibility,
                                size: 18,
                              ),
                              onPressed: () =>
                                  setDialogState(() => obscure = !obscure),
                            ),
                          ],
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'Minimum 6 characters required'
                          : null,
                    ),
                  ],
                ),
              ),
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
              child: const Text('Send Email'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      final err = await adminProvider.resendUserCredentials(
        userId: user.id,
        password: passwordCtrl.text,
      );
      if (!mounted) return;
      if (err == null) {
        Helpers.showSnackBar(
          context,
          'Login ID & new temporary password sent to ${user.email}.',
          isSuccess: true,
        );
      } else {
        Helpers.showSnackBar(context, err, isError: true);
      }
    }
  }

  Future<void> _showEditUserDialog(AdminUserSummary user) async {
    final nameCtrl = TextEditingController(text: user.name);
    final mobileCtrl = TextEditingController(text: user.mobile);
    final geminiKeyCtrl = TextEditingController(text: user.geminiApiKey);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: const Text('Edit User Profile'),
        content: SizedBox(
          width: 400,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: mobileCtrl,
                  decoration: const InputDecoration(labelText: 'Mobile Number'),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: geminiKeyCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Gemini API Key',
                    hintText: 'AIza...',
                    prefixIcon: Icon(Icons.vpn_key_outlined, size: 18),
                  ),
                ),
              ],
            ),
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
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final adminProvider = Provider.of<AdminProvider>(context, listen: false);
      final err = await adminProvider.updateUser(
        userId: user.id,
        name: nameCtrl.text,
        mobile: mobileCtrl.text,
        geminiApiKey: geminiKeyCtrl.text,
      );
      if (!mounted) return;
      if (err == null) {
        Helpers.showSnackBar(context, 'User profile updated', isSuccess: true);
      } else {
        Helpers.showSnackBar(context, err, isError: true);
      }
    }
  }

  Future<void> _toggleStatus(AdminUserSummary user) async {
    final nextActive = !user.isActive;
    final adminProvider = Provider.of<AdminProvider>(context, listen: false);
    final err = await adminProvider.toggleUserStatus(
      userId: user.id,
      isActive: nextActive,
    );
    if (!mounted) return;
    if (err == null) {
      Helpers.showSnackBar(
        context,
        nextActive ? '${user.name} activated' : '${user.name} deactivated',
        isSuccess: true,
      );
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
      initialDateRange: adminProvider.userCustomDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null) {
      adminProvider.setUserDateFilter(AdminDateRangePreset.custom, customRange: picked);
    }
  }

  void _openUserFilterSheet(BuildContext context) {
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
                    'Filter Users',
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
                'Registration Date',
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
                  final selected = provider.userDatePreset == preset;
                  return ChoiceChip(
                    label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) {
                      if (preset == AdminDateRangePreset.custom) {
                        _pickCustomDateRange(provider);
                      } else {
                        provider.setUserDateFilter(preset);
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Account Status',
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
                children: [
                  _statusChip(provider, 'all', 'All Users'),
                  _statusChip(provider, 'active', 'Active'),
                  _statusChip(provider, 'inactive', 'Inactive'),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        provider.resetUserFilters();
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('User Management (${adminProvider.totalUsersCount})'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Filter Users',
            onPressed: () => _openUserFilterSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_outlined),
            tooltip: 'Create User',
            onPressed: adminProvider.isMutatingUser ? null : _showCreateUserDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Users',
            onPressed: () => adminProvider.fetchUsers(refresh: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: adminProvider.isMutatingUser ? null : _showCreateUserDialog,
        backgroundColor: AppColors.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Create User'),
      ),
      body: Column(
        children: [
          // Clean Search Bar Only
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(
              controller: _searchController,
              onSubmitted: (val) => adminProvider.setUserSearch(val),
              onChanged: (val) {
                if (val.isEmpty) adminProvider.setUserSearch('');
              },
              decoration: InputDecoration(
                hintText: 'Search by name, email, or mobile...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          adminProvider.setUserSearch('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // Users List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => adminProvider.fetchUsers(refresh: true),
              child: adminProvider.isLoadingUsers && adminProvider.users.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: AdminLoadingSkeleton(itemCount: 5, height: 108),
                    )
                  : adminProvider.users.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 60),
                            EmptyState(
                              icon: Icons.people_outline,
                              title: 'No Users Found',
                              subtitle:
                                  'Try adjusting your search or filters, or create a new user account.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 84),
                          itemCount:
                              adminProvider.users.length + (adminProvider.hasMoreUsers ? 1 : 0),
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            if (index == adminProvider.users.length) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: OutlinedButton(
                                    onPressed: adminProvider.isLoadingUsers
                                        ? null
                                        : () => adminProvider.fetchUsers(loadMore: true),
                                    child: adminProvider.isLoadingUsers
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : Text(
                                            'Load More (${adminProvider.users.length} of ${adminProvider.totalUsersCount})',
                                          ),
                                  ),
                                ),
                              );
                            }

                            final user = adminProvider.users[index];
                            return _buildUserTile(user);
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(AdminProvider provider, String value, String label) {
    final selected = provider.userStatusFilter == value;
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => provider.setUserStatusFilter(value),
    );
  }

  Widget _buildUserTile(AdminUserSummary user) {
    final regDate = user.createdAt != null
        ? DateFormat('dd MMM yyyy').format(user.createdAt!.toLocal())
        : '—';
    final lastAct = user.lastActiveAt != null
        ? DateFormat('dd MMM, hh:mm a').format(user.lastActiveAt!.toLocal())
        : 'Never';

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AdminUserDetailsScreen(
              userId: user.id,
              initialUser: user,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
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
                  radius: 20,
                  backgroundColor: user.isAdmin
                      ? AppColors.accent.withValues(alpha: 0.14)
                      : AppColors.primary.withValues(alpha: 0.08),
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                    style: TextStyle(
                      color: user.isAdmin ? AppColors.accent : AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.name.isNotEmpty ? user.name : 'Unnamed User',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AdminStatusBadge.role(user.role),
                          const SizedBox(width: 6),
                          AdminStatusBadge.userStatus(user.isActive),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (user.mobile.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          user.mobile,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'view') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AdminUserDetailsScreen(
                            userId: user.id,
                            initialUser: user,
                          ),
                        ),
                      );
                    } else if (action == 'edit') {
                      _showEditUserDialog(user);
                    } else if (action == 'resend') {
                      _showResendCredentialsDialog(user);
                    } else if (action == 'toggle') {
                      _toggleStatus(user);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'view',
                      child: Text('View Details & Cards'),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit Profile'),
                    ),
                    const PopupMenuItem(
                      value: 'resend',
                      child: Text('Resend Login Email'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(
                        user.isActive ? 'Deactivate User' : 'Activate User',
                        style: TextStyle(
                          color: user.isActive ? AppColors.error : AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: AppColors.borderLight),
            ),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _statPill(Icons.credit_card, '${user.totalCards} Cards'),
                _statPill(Icons.contacts_outlined, '${user.totalContacts} Contacts'),
                _statPill(Icons.calendar_today_outlined, 'Joined $regDate'),
                _statPill(Icons.access_time, 'Active $lastAct'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

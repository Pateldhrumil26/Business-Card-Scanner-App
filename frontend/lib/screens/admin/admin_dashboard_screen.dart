import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_card.dart';
import 'admin_user_details_screen.dart';
import 'widgets/admin_shared_widgets.dart';

class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenUsersTab;
  final VoidCallback? onOpenCardsTab;

  const AdminDashboardScreen({
    super.key,
    this.onOpenUsersTab,
    this.onOpenCardsTab,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<AdminProvider>(context, listen: false).fetchDashboardStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = Provider.of<AdminProvider>(context);
    final stats = adminProvider.dashboardStats;
    final isLoading = adminProvider.isLoadingDashboard;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Statistics',
            onPressed: () => adminProvider.fetchDashboardStats(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => adminProvider.fetchDashboardStats(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Overview Header Banner (Clean Navy Surface, no flashy gradients)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'System Administration',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Monitor user accounts, scanned business cards, and CRM activity.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (adminProvider.dashboardError != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    adminProvider.dashboardError!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),

              // Statistics Grid (5 KPI Cards)
              const Text(
                'Platform Statistics',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              if (isLoading && stats.totalUsers == 0)
                const AdminLoadingSkeleton(itemCount: 3, height: 80)
              else ...[
                Row(
                  children: [
                    StatCard(
                      title: 'Total Users',
                      value: '${stats.totalUsers}',
                      icon: Icons.people_outline,
                      iconColor: AppColors.accent,
                      onTap: widget.onOpenUsersTab,
                    ),
                    const SizedBox(width: 12),
                    StatCard(
                      title: 'Active Users',
                      value: '${stats.activeUsers}',
                      icon: Icons.verified_user_outlined,
                      iconColor: AppColors.success,
                      onTap: widget.onOpenUsersTab,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatCard(
                      title: 'Scanned Cards',
                      value: '${stats.totalScannedCards}',
                      icon: Icons.credit_card_outlined,
                      iconColor: AppColors.primary,
                      onTap: widget.onOpenCardsTab,
                    ),
                    const SizedBox(width: 12),
                    StatCard(
                      title: 'Total Contacts',
                      value: '${stats.totalContacts}',
                      icon: Icons.contacts_outlined,
                      iconColor: AppColors.info,
                      onTap: widget.onOpenCardsTab,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatCard(
                      title: 'Recent Scans (7 Days)',
                      value: '${stats.recentScansCount}',
                      icon: Icons.document_scanner_outlined,
                      iconColor: AppColors.warning,
                      onTap: widget.onOpenCardsTab,
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              // Recent Activity Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent User Activity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (widget.onOpenUsersTab != null)
                    TextButton(
                      onPressed: widget.onOpenUsersTab,
                      child: const Text('View All Users'),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              if (isLoading && stats.recentActivity.isEmpty)
                const AdminLoadingSkeleton(itemCount: 4, height: 76)
              else if (stats.recentActivity.isEmpty)
                const EmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: 'No User Activity Yet',
                  subtitle: 'Registered users and their scanned card activity will appear here.',
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: stats.recentActivity.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final activity = stats.recentActivity[index];
                    final latestStr = activity.latestScanDate != null
                        ? DateFormat('dd MMM yyyy, hh:mm a')
                            .format(activity.latestScanDate!.toLocal())
                        : 'No scans yet';

                    return InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AdminUserDetailsScreen(userId: activity.id),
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
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 21,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                              child: Text(
                                activity.name.isNotEmpty
                                    ? activity.name[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: AppColors.primary,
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
                                          activity.name.isNotEmpty ? activity.name : 'Unnamed User',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      AdminStatusBadge.userStatus(activity.isActive),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    activity.email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.credit_card,
                                          size: 13, color: AppColors.accent),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${activity.scannedCardsCount} cards',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Icon(Icons.schedule,
                                          size: 13, color: AppColors.textMuted),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          latestStr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/qr_scanner/providers/qr_generator_provider.dart';

class QrShareManagementScreen extends StatefulWidget {
  const QrShareManagementScreen({super.key});

  @override
  State<QrShareManagementScreen> createState() => _QrShareManagementScreenState();
}

class _QrShareManagementScreenState extends State<QrShareManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<QrGeneratorProvider>(context, listen: false).fetchShares();
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Active':
        return AppColors.success;
      case 'Used':
        return AppColors.warning;
      default:
        return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QrGeneratorProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Manage Shareable Links')),
      body: provider.isLoading && provider.shares.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : provider.shares.isEmpty
              ? const Center(
                  child: Text(
                    'No shareable QR links created yet.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => provider.fetchShares(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: provider.shares.length,
                    itemBuilder: (_, idx) {
                      final share = provider.shares[idx];
                      final status = share.statusLabel;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      share.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _statusColor(status).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: _statusColor(status),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${share.category.toUpperCase()} • ${share.linkType == 'one_time' ? 'One-Time' : 'Public'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                share.expiresAt != null
                                    ? 'Expires: ${DateFormat('dd MMM yyyy, hh:mm a').format(share.expiresAt!.toLocal())}'
                                    : 'Expires: Never',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (share.isActive) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () async {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Revoke Share Link?'),
                                          content: const Text(
                                            'Anyone with this link will no longer be able to view the shared details.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(ctx).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.error,
                                              ),
                                              onPressed: () => Navigator.of(ctx).pop(true),
                                              child: const Text('Revoke'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed != true || !mounted) return;
                                      final ok = await provider.revokeShare(share.id);
                                      if (mounted && ok) {
                                        Helpers.showSnackBar(
                                          context,
                                          'Share link revoked.',
                                          isSuccess: true,
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.block,
                                      size: 16,
                                      color: AppColors.error,
                                    ),
                                    label: const Text(
                                      'Revoke Link',
                                      style: TextStyle(color: AppColors.error),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

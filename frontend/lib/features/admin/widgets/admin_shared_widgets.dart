import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/features/admin/models/admin_models.dart';

class AdminStatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const AdminStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  factory AdminStatusBadge.userStatus(bool isActive) {
    return AdminStatusBadge(
      label: isActive ? 'Active' : 'Inactive',
      color: isActive ? AppColors.success : AppColors.error,
    );
  }

  factory AdminStatusBadge.scanStatus(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const AdminStatusBadge(label: 'Completed', color: AppColors.success);
      case 'processing':
      case 'pending':
        return const AdminStatusBadge(label: 'Processing', color: AppColors.warning);
      case 'failed':
        return const AdminStatusBadge(label: 'Failed', color: AppColors.error);
      default:
        return AdminStatusBadge(label: status, color: AppColors.textSecondary);
    }
  }

  factory AdminStatusBadge.role(String role) {
    final isAdmin = role.toLowerCase() == 'admin';
    return AdminStatusBadge(
      label: isAdmin ? 'Admin' : 'User',
      color: isAdmin ? AppColors.accent : AppColors.textSecondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class AdminLoadingSkeleton extends StatelessWidget {
  final int itemCount;
  final double height;

  const AdminLoadingSkeleton({
    super.key,
    this.itemCount = 4,
    this.height = 88,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Container(
        height: height,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 14,
                    width: 140,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 11,
                    width: 210,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 10,
                    width: 110,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminCardImage extends StatelessWidget {
  final String imageUrl;
  final double width;
  final double height;
  final BoxFit fit;

  const AdminCardImage({
    super.key,
    required this.imageUrl,
    this.width = 76,
    this.height = 50,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.trim().isEmpty) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: const Icon(Icons.credit_card, color: AppColors.textMuted, size: 22),
      );
    }

    final isNetwork = imageUrl.startsWith('http://') || imageUrl.startsWith('https://');
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
          color: AppColors.surfaceVariant,
        ),
        child: isNetwork
            ? Image.network(
                imageUrl,
                fit: fit,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              )
            : Image.file(
                File(imageUrl),
                fit: fit,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              ),
      ),
    );
  }
}

class AdminScannedCardTile extends StatelessWidget {
  final AdminScannedCardItem item;
  final bool showOwner;
  final VoidCallback onTap;

  const AdminScannedCardTile({
    super.key,
    required this.item,
    this.showOwner = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scanDateStr = item.createdAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(item.createdAt!.toLocal())
        : 'Unknown date';

    return InkWell(
      onTap: onTap,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminCardImage(imageUrl: item.originalImage, width: 84, height: 54),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.displayPersonName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AdminStatusBadge.scanStatus(item.processingStatus),
                        ],
                      ),
                      if (item.displayCompany.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.displayDesignation.isNotEmpty
                              ? '${item.displayDesignation} • ${item.displayCompany}'
                              : item.displayCompany,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          if (item.displayPhone.isNotEmpty)
                            _metaChip(Icons.phone_outlined, item.displayPhone),
                          if (item.displayEmail.isNotEmpty)
                            _metaChip(Icons.email_outlined, item.displayEmail),
                          if (item.displayCity.isNotEmpty)
                            _metaChip(Icons.location_on_outlined, item.displayCity),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.borderLight),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (showOwner)
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline, size: 14, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.ownerName.isNotEmpty
                                ? '${item.ownerName} (${item.ownerEmail})'
                                : item.ownerEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox.shrink(),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule, size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      scanDateStr,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

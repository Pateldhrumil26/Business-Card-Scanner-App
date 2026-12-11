import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';

class ExpoStatusBadge extends StatelessWidget {
  final ExpoLiveStatus status;
  final bool compact;

  const ExpoStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final (String label, Color bg, Color fg, Color dot) = switch (status) {
      ExpoLiveStatus.ongoing => (
          'Ongoing',
          AppColors.greenTint,
          AppColors.green,
          const Color(0xFF10B981),
        ),
      ExpoLiveStatus.upcoming => (
          'Upcoming',
          AppColors.blueTint,
          AppColors.accent,
          AppColors.brandBlue,
        ),
      ExpoLiveStatus.closed => (
          'Closed',
          AppColors.surfaceVariant,
          AppColors.textSecondary,
          AppColors.textMuted,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: fg,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class ExpoRegistrationBadge extends StatelessWidget {
  final ExpoRegistrationStatus status;

  const ExpoRegistrationBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      ExpoRegistrationStatus.open => (AppColors.greenTint, AppColors.green),
      ExpoRegistrationStatus.soon => (AppColors.amberTint, AppColors.amber),
      ExpoRegistrationStatus.closed => (AppColors.dangerTint, AppColors.error),
      ExpoRegistrationStatus.unknown => (
          AppColors.surfaceVariant,
          AppColors.textSecondary,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        ExpoModel.regStatusLabel(status),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class ExpoVerifiedBadge extends StatelessWidget {
  final ExpoVerificationStatus status;

  const ExpoVerifiedBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    if (status == ExpoVerificationStatus.verified) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.greenTint,
          borderRadius: BorderRadius.circular(999),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.shieldCheck, size: 12, color: AppColors.green),
            SizedBox(width: 4),
            Text(
              'Verified Source',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.green,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.amberTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status == ExpoVerificationStatus.pending
            ? 'Verification Pending'
            : 'Unverified',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.amber,
        ),
      ),
    );
  }
}

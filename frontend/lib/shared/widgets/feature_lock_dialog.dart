import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/features/subscription/screens/premium_plans_screen.dart';

/// Reusable modal shown when a user taps a feature locked by their plan.
class FeatureLockDialog {
  static Future<void> show(
    BuildContext context, {
    required String featureKey,
    required String featureName,
    required String description,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _FeatureLockDialogBody(
        featureKey: featureKey,
        featureName: featureName,
        description: description,
      ),
    );
  }
}

class _FeatureLockDialogBody extends StatefulWidget {
  final String featureKey;
  final String featureName;
  final String description;

  const _FeatureLockDialogBody({
    required this.featureKey,
    required this.featureName,
    required this.description,
  });

  @override
  State<_FeatureLockDialogBody> createState() => _FeatureLockDialogBodyState();
}

class _FeatureLockDialogBodyState extends State<_FeatureLockDialogBody> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final subProvider = context.read<SubscriptionProvider>();
    await subProvider.fetchMySubscription();
    if (!mounted) return;
    setState(() => _refreshing = false);

    final isUnlocked = widget.featureKey == SubscriptionProvider.featureMonthlyScanLimit
        ? !subProvider.hasReachedMonthlyScanLimit
        : subProvider.hasFeature(widget.featureKey);

    if (isUnlocked) {
      Navigator.of(context).pop();
      Helpers.showSnackBar(
        context,
        '${widget.featureName} is now unlocked!',
        isSuccess: true,
      );
    } else {
      Helpers.showSnackBar(
        context,
        '${widget.featureName} is still locked on your current plan.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final subProvider = context.watch<SubscriptionProvider>();
    final planName = subProvider.subscription?.planName ?? 'Free Plan';

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.amberTint,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: 0.28),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                LucideIcons.lock,
                size: 26,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${widget.featureName} Locked',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.description}\n\nUpgrade to Starter (₹50/mo) or ScanX Pro (₹100/mo) to unlock this feature.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Current Plan: $planName',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PremiumPlansScreen(),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.crown, size: 16),
                label: const Text('Buy Plan & Unlock'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _refreshing ? null : _refresh,
                    icon: _refreshing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.refreshCw, size: 14),
                    label: Text(_refreshing ? 'Checking...' : 'Refresh'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

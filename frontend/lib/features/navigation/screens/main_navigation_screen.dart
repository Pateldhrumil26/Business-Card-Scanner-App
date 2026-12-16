import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/document_scanner_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/expo_finder/providers/expo_provider.dart';
import 'package:frontend/features/expo_finder/screens/expo_finder_screen.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/shared/animations/screen_entry_animation.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/feature_lock_dialog.dart';
import 'package:frontend/features/contacts/screens/contact_list_screen.dart';
import 'package:frontend/features/dashboard/screens/dashboard_screen.dart';
import 'package:frontend/features/profile/screens/profile_screen.dart';
import 'package:frontend/features/scanner/screens/batch_review_screen.dart';
import 'package:frontend/features/scanner/screens/ocr_processing_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  // Tab positions: 0 = Home, 1 = Expos, 2 = Center Scan FAB, 3 = Contacts, 4 = Profile
  late int _currentIndex;
  bool _isLaunchingScanner = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex == 2 ? 0 : widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<SubscriptionProvider>().fetchMySubscription();
      }
    });
  }

  void _onTabSelected(int index) {
    if (index == 2) {
      _openScanSheet();
      return;
    }
    if (_currentIndex != index) {
      setState(() => _currentIndex = index);
      if (index == 1) {
        context.read<ExpoProvider>().fetchExpos(refresh: true);
      } else if (index == 4) {
        context.read<SubscriptionProvider>().fetchMySubscription();
      }
    }
  }

  void _openContactsTab() {
    setState(() => _currentIndex = 3);
  }

  void _openScanSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x730F172A),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick Scan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Select what you want to capture with AI',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  AppCircleIconButton(
                    icon: AppIcons.close,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2-Card Visual Grid (Business Card + Batch Cards; Docs & QR hidden)
              Builder(
                builder: (sheetCtx) {
                  final subProvider = sheetCtx.watch<SubscriptionProvider>();
                  final batchUnlocked = subProvider.hasFeature(
                    SubscriptionProvider.featureBatchScanning,
                  );
                  final limitReached = subProvider.hasReachedMonthlyScanLimit;

                  return Row(
                    children: [
                      Expanded(
                        child: _buildQuickScanOption(
                          icon: LucideIcons.idCard,
                          iconBg: limitReached
                              ? AppColors.surfaceVariant
                              : AppColors.blueTint,
                          iconColor: limitReached
                              ? AppColors.textMuted
                              : AppColors.brandBlue,
                          hoverColor: AppColors.blueTint,
                          title: 'Business Card',
                          subtitle: limitReached
                              ? 'Limit reached (${subProvider.monthlyScansUsed}/${subProvider.activeCycleScanLimit})'
                              : '${subProvider.remainingMonthlyScans}/${subProvider.activeCycleScanLimit} scans left',
                          isLocked: limitReached,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _startNativeDocumentScan(isBatch: false);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildQuickScanOption(
                          icon: LucideIcons.layers,
                          iconBg: batchUnlocked
                              ? AppColors.purpleTint
                              : AppColors.surfaceVariant,
                          iconColor: batchUnlocked
                              ? AppColors.purple
                              : AppColors.textMuted,
                          hoverColor: AppColors.purpleTint,
                          title: 'Batch Cards',
                          subtitle: batchUnlocked
                              ? 'Scan up to ${subProvider.batchScanLimit} cards'
                              : 'Locked • Upgrade to unlock',
                          isLocked: !batchUnlocked,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            if (!batchUnlocked) {
                              FeatureLockDialog.show(
                                context,
                                featureKey:
                                    SubscriptionProvider.featureBatchScanning,
                                featureName: 'Batch Scanning',
                                description:
                                    'Scan and process multiple business cards in one session.',
                              );
                              return;
                            }
                            _startNativeDocumentScan(isBatch: true);
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickScanOption({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required Color hoverColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isLocked = false,
  }) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.96,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          hoverColor: hoverColor.withValues(alpha: 0.45),
          splashColor: hoverColor.withValues(alpha: 0.6),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isLocked
                    ? AppColors.amber.withValues(alpha: 0.45)
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, color: iconColor, size: 20),
                    ),
                    if (isLocked)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.amberTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.lock,
                              size: 11,
                              color: AppColors.amber,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'PRO',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.amber,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startNativeDocumentScan({required bool isBatch}) async {
    if (_isLaunchingScanner) return;
    _isLaunchingScanner = true;
    try {
      final subProvider = context.read<SubscriptionProvider>();
      await subProvider.fetchMySubscription();
      if (!mounted) return;

      if (subProvider.hasReachedMonthlyScanLimit) {
        final periodWord = subProvider.isAnnualSubscription ? 'annual' : 'monthly';
        await FeatureLockDialog.show(
          context,
          featureKey: SubscriptionProvider.featureMonthlyScanLimit,
          featureName: 'Scan Limit',
          description:
              'You have used ${subProvider.monthlyScansUsed} of ${subProvider.activeCycleScanLimit} $periodWord card scans on your current plan.',
        );
        return;
      }

      if (isBatch && !subProvider.hasFeature(SubscriptionProvider.featureBatchScanning)) {
        await FeatureLockDialog.show(
          context,
          featureKey: SubscriptionProvider.featureBatchScanning,
          featureName: 'Batch Scanning',
          description: 'Scan and process multiple business cards in one session.',
        );
        return;
      }

      final pageLimit = isBatch
          ? subProvider.remainingMonthlyScans.clamp(1, subProvider.batchScanLimit)
          : 2;

      final images = await DocumentScannerHelper.scanCards(
        isBatch: isBatch,
        pageLimit: pageLimit,
      );

      if (images.isNotEmpty && mounted) {
        if (isBatch) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BatchReviewScreen(photos: images),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OcrProcessingScreen(
                cardImageFile: images.first,
                backImageFile: images.length > 1 ? images[1] : null,
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[Native Document Scanner Error]: $e');
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Card scanning is only supported on Android & iOS mobile devices.'
            : 'Unable to open scanner. Please try again.';
        Helpers.showSnackBar(context, msg, isError: true);
      }
    } finally {
      _isLaunchingScanner = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Map _currentIndex (0 = Home, 1 = Expos, 3 = Contacts, 4 = Profile) into 4-item IndexedStack (0..3)
    int stackIndex = 0;
    if (_currentIndex == 1) {
      stackIndex = 1;
    } else if (_currentIndex == 3) {
      stackIndex = 2;
    } else if (_currentIndex == 4) {
      stackIndex = 3;
    }

    final screens = [
      DashboardScreen(
        onStartScan: _openScanSheet,
        onScanCard: () => _startNativeDocumentScan(isBatch: false),
        onOpenContacts: _openContactsTab,
      ),
      const ExpoFinderScreen(),
      const ContactListScreen(),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
      body: ScreenEntryAnimation(
        animationKey: ValueKey<int>(stackIndex),
        child: IndexedStack(
          index: stackIndex,
          children: screens,
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _buildNavItem(
                  index: 0,
                  icon: AppIcons.home,
                  label: 'Home',
                ),
                _buildNavItem(
                  index: 1,
                  icon: AppIcons.expos,
                  label: 'Expos',
                ),
                // Elevated Center Scan FAB (56x56, 4px white ring, ~22px protrusion)
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned(
                        top: -22,
                        child: PressableScale(
                          onTap: _openScanSheet,
                          pressedScale: 0.94,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: AppColors.fabGradient,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.brandBlue.withValues(alpha: 0.46),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              AppIcons.scan,
                              color: Colors.white,
                              size: 23,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        child: GestureDetector(
                          onTap: _openScanSheet,
                          child: const Text(
                            'Scan',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.brandBlue,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildNavItem(
                  index: 3,
                  icon: AppIcons.contacts,
                  label: 'Contacts',
                ),
                _buildNavItem(
                  index: 4,
                  icon: AppIcons.profile,
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? AppColors.brandBlue : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: () => _onTabSelected(index),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.06),
        highlightColor: Colors.transparent,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: color,
            height: 1.0,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

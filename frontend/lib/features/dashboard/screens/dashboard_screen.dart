import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/document_scanner_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/contacts/widgets/contact_card.dart';
import 'package:frontend/features/contacts/widgets/contact_quick_detail_sheet.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/feature_lock_dialog.dart';
import 'package:frontend/shared/widgets/stat_card.dart';
import 'package:frontend/features/contacts/screens/contact_list_screen.dart';
import 'package:frontend/features/scanner/screens/ocr_processing_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onStartScan;
  final VoidCallback? onScanCard;
  final VoidCallback? onScanQr;
  final VoidCallback? onScanDoc;
  final VoidCallback? onOpenContacts;

  const DashboardScreen({
    super.key,
    this.onStartScan,
    this.onScanCard,
    this.onScanQr,
    this.onScanDoc,
    this.onOpenContacts,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboard();
    });
  }

  Future<void> _loadDashboard({bool showToastOnSync = false}) async {
    final dashProvider = Provider.of<DashboardProvider>(context, listen: false);
    final contactProvider =
        Provider.of<ContactProvider>(context, listen: false);
    final subProvider =
        Provider.of<SubscriptionProvider>(context, listen: false);
    await Future.wait([
      dashProvider.fetchDashboardData(),
      contactProvider.loadFolders(),
      subProvider.fetchMySubscription(),
    ]);
    if (showToastOnSync && mounted) {
      Helpers.showSnackBar(
        context,
        'All contacts & PDFs synced to cloud',
        isSuccess: true,
      );
    }
  }

  Future<void> _fallbackSingleCardScan() async {
    try {
      final images = await DocumentScannerHelper.scanCards(
        isBatch: false,
        pageLimit: 2,
      );
      if (images.isNotEmpty && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OcrProcessingScreen(
              cardImageFile: images.first,
              backImageFile: images.length > 1 ? images[1] : null,
            ),
          ),
        );
      }
    } catch (e) {
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (mounted && !isCancelled) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Card scanning is only supported on Android & iOS mobile devices.'
            : 'Unable to open scanner. Please try again.';
        Helpers.showSnackBar(context, msg, isError: true);
      }
    }
  }

  void _navigateToContacts() {
    if (widget.onOpenContacts != null) {
      widget.onOpenContacts!();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ContactListScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final dashProvider = Provider.of<DashboardProvider>(context);
    final subProvider = Provider.of<SubscriptionProvider>(context);
    final analyticsUnlocked = subProvider.hasFeature(
      SubscriptionProvider.featurePremiumAnalytics,
    );
    final aiUnlocked = subProvider.hasFeature(
      SubscriptionProvider.featureAdvancedAi,
    );
    final user = authProvider.user;
    final userName = (user?.name != null && user!.name.trim().isNotEmpty)
        ? user.name.trim()
        : 'User';
    final hasAvatar =
        user?.avatarUrl != null && user!.avatarUrl!.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        toolbarHeight: 64,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: AppColors.brandBlue,
                shape: BoxShape.circle,
                boxShadow: AppColors.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: hasAvatar
                  ? Image.network(
                      user.avatarUrl!,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Text(
                        Helpers.getInitials(userName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : Text(
                      Helpers.getInitials(userName),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, $userName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'ScanX Smart Workspace',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: AppHeaderIconButton(
              icon: AppIcons.search,
              tooltip: 'Search Contacts',
              size: 36,
              iconSize: 17,
              onTap: _navigateToContacts,
            ),
          ),
          const SizedBox(width: 7),
          Center(
            child: AppHeaderIconButton(
              icon: AppIcons.refresh,
              tooltip: 'Sync Workspace',
              size: 36,
              iconSize: 17,
              onTap: () => _loadDashboard(showToastOnSync: true),
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadDashboard(showToastOnSync: true),
        color: AppColors.brandBlue,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cobalt Hero Banner with ScanX Brand Wave Background
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.heroStart,
                  borderRadius: BorderRadius.circular(16),
                  image: const DecorationImage(
                    image: AssetImage('assets/images/hero_bg.png'),
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.brandBlue.withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: aiUnlocked
                            ? null
                            : () => FeatureLockDialog.show(
                                  context,
                                  featureKey:
                                      SubscriptionProvider.featureAdvancedAi,
                                  featureName: 'Advanced AI Extraction',
                                  description:
                                      'High-accuracy Gemini AI parsing for multi-person and complex business cards.',
                                ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                aiUnlocked ? AppIcons.sparkles : LucideIcons.lock,
                                size: 13,
                                color: const Color(0xFFEFF6FF),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                aiUnlocked
                                    ? 'AI-Powered Scanner'
                                    : 'Standard OCR • AI Locked',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFEFF6FF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Scan Anything in Seconds',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Padding(
                        padding: EdgeInsets.only(right: 48),
                        child: Text(
                          'Capture and extract business card contact details with instant AI OCR.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFFDBEAFE),
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      PressableScale(
                        onTap: () {
                          if (widget.onStartScan != null) {
                            widget.onStartScan!();
                          } else {
                            _fallbackSingleCardScan();
                          }
                        },
                        pressedScale: 0.95,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Start Quick Scan',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                AppIcons.next,
                                size: 15,
                                color: AppColors.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3 Statistics Cards (Blue, Purple, Green)
              Row(
                children: [
                  StatCard(
                    title: 'Cards Scanned',
                    value: analyticsUnlocked
                        ? dashProvider.stats.totalScannedCards.toString()
                        : '•••',
                    icon: analyticsUnlocked
                        ? AppIcons.contacts
                        : LucideIcons.lock,
                    iconColor: analyticsUnlocked
                        ? AppColors.brandBlue
                        : AppColors.amber,
                    iconBgColor: analyticsUnlocked
                        ? AppColors.blueTint
                        : AppColors.amberTint,
                    onTap: analyticsUnlocked
                        ? null
                        : () => FeatureLockDialog.show(
                              context,
                              featureKey:
                                  SubscriptionProvider.featurePremiumAnalytics,
                              featureName: 'Premium Analytics',
                              description:
                                  'Detailed scan & contact activity insights.',
                            ),
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Saved Contacts',
                    value: analyticsUnlocked
                        ? dashProvider.stats.totalContacts.toString()
                        : '•••',
                    icon: analyticsUnlocked ? AppIcons.users : LucideIcons.lock,
                    iconColor:
                        analyticsUnlocked ? AppColors.purple : AppColors.amber,
                    iconBgColor: analyticsUnlocked
                        ? AppColors.purpleTint
                        : AppColors.amberTint,
                    onTap: analyticsUnlocked
                        ? _navigateToContacts
                        : () => FeatureLockDialog.show(
                              context,
                              featureKey:
                                  SubscriptionProvider.featurePremiumAnalytics,
                              featureName: 'Premium Analytics',
                              description:
                                  'Detailed scan & contact activity insights.',
                            ),
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Companies',
                    value: analyticsUnlocked
                        ? dashProvider.stats.totalCompanies.toString()
                        : '•••',
                    icon: analyticsUnlocked
                        ? AppIcons.building
                        : LucideIcons.lock,
                    iconColor:
                        analyticsUnlocked ? AppColors.green : AppColors.amber,
                    iconBgColor: analyticsUnlocked
                        ? AppColors.greenTint
                        : AppColors.amberTint,
                    onTap: analyticsUnlocked
                        ? null
                        : () => FeatureLockDialog.show(
                              context,
                              featureKey:
                                  SubscriptionProvider.featurePremiumAnalytics,
                              featureName: 'Premium Analytics',
                              description:
                                  'Detailed scan & contact activity insights.',
                            ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Recent Contacts Section Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'RECENT CONTACTS',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: _navigateToContacts,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Text(
                        'View All',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandBlue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Recent Contacts List
              if (dashProvider.recentContacts.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        AppIcons.contacts,
                        size: 32,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No contacts saved yet',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Scan your first business card to build your smart directory.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: dashProvider.recentContacts.length,
                  itemBuilder: (_, index) {
                    final ContactModel contact =
                        dashProvider.recentContacts[index];
                    return ContactCard(
                      contact: contact,
                      showViewButton: true,
                      onTap: () => showContactQuickDetailSheet(context, contact),
                    );
                  },
                ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

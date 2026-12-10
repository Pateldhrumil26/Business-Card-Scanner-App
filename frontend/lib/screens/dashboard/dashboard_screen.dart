import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/document_scanner_helper.dart';
import '../../core/utils/helpers.dart';
import '../../features/qr_scanner/screens/qr_scanner_screen.dart';
import '../../models/contact_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/contact_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/contact_card.dart';
import '../../widgets/contact_quick_detail_sheet.dart';
import '../../widgets/pressable_scale.dart';
import '../../widgets/stat_card.dart';
import '../contacts/contact_list_screen.dart';
import '../scanner/ocr_processing_screen.dart';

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
    await Future.wait([
      dashProvider.fetchDashboardData(),
      contactProvider.loadFolders(),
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
          _buildHeaderIconButton(
            icon: LucideIcons.search,
            tooltip: 'Search Contacts',
            onPressed: _navigateToContacts,
          ),
          const SizedBox(width: 7),
          _buildHeaderIconButton(
            icon: LucideIcons.refreshCw,
            tooltip: 'Sync Workspace',
            onPressed: () => _loadDashboard(showToastOnSync: true),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.sparkles,
                              size: 13,
                              color: Color(0xFFEFF6FF),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'AI-Powered Scanner',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFEFF6FF),
                              ),
                            ),
                          ],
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
                          'Digitize business cards, QR codes, and A4 PDF documents with instant OCR.',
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
                                LucideIcons.chevronRight,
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
              const SizedBox(height: 14),

              // 3 Quick Launch Cards (Scan Card, Scan QR, Scan Doc)
              Row(
                children: [
                  Expanded(
                    child: _buildQuickLaunchCard(
                      icon: LucideIcons.idCard,
                      iconBg: AppColors.blueTint,
                      iconColor: AppColors.brandBlue,
                      title: 'Scan Card',
                      onTap: widget.onScanCard ?? _fallbackSingleCardScan,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuickLaunchCard(
                      icon: LucideIcons.qrCode,
                      iconBg: AppColors.greenTint,
                      iconColor: AppColors.green,
                      title: 'Scan QR',
                      onTap: widget.onScanQr ??
                          () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const QrScannerScreen(),
                              ),
                            );
                          },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuickLaunchCard(
                      icon: LucideIcons.fileText,
                      iconBg: AppColors.amberTint,
                      iconColor: AppColors.amber,
                      title: 'Scan Doc',
                      onTap: widget.onScanDoc ??
                          widget.onStartScan ??
                          _fallbackSingleCardScan,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3 Statistics Cards (Blue, Purple, Green)
              Row(
                children: [
                  StatCard(
                    title: 'Cards Scanned',
                    value: dashProvider.stats.totalScannedCards.toString(),
                    icon: LucideIcons.idCard,
                    iconColor: AppColors.brandBlue,
                    iconBgColor: AppColors.blueTint,
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Saved Contacts',
                    value: dashProvider.stats.totalContacts.toString(),
                    icon: LucideIcons.users,
                    iconColor: AppColors.purple,
                    iconBgColor: AppColors.purpleTint,
                    onTap: _navigateToContacts,
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Companies',
                    value: dashProvider.stats.totalCompanies.toString(),
                    icon: LucideIcons.building2,
                    iconColor: AppColors.green,
                    iconBgColor: AppColors.greenTint,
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
                        LucideIcons.idCard,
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

  Widget _buildQuickLaunchCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.96,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          hoverColor: iconBg.withValues(alpha: 0.4),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                const SizedBox(height: 7),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        onTap: onPressed,
        pressedScale: 0.94,
        child: Material(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(icon, color: AppColors.textPrimary, size: 17),
            ),
          ),
        ),
      ),
    );
  }
}

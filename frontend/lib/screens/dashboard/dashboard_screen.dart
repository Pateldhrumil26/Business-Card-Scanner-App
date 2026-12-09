import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/contact_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/contact_provider.dart';
import '../../widgets/contact_card.dart';
import '../../widgets/stat_card.dart';
import '../../core/utils/document_scanner_helper.dart';
import '../../core/utils/helpers.dart';
import '../contacts/contact_details_screen.dart';
import '../contacts/contact_list_screen.dart';
import '../../features/qr_scanner/screens/qr_generator_screen.dart';
import '../../features/qr_scanner/screens/qr_history_screen.dart';
import '../../features/qr_scanner/screens/qr_scanner_screen.dart';
import '../../features/qr_scanner/screens/qr_share_management_screen.dart';
import '../../features/document_scanner/screens/document_library_screen.dart';
import '../../features/qr_scanner/screens/qr_history_screen.dart';
import '../auth/login_screen.dart';
import '../subscription/subscription_details_screen.dart';
import '../scanner/ocr_processing_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _activeMode = 0; // 0 = Business Cards, 1 = QR & Barcodes

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboard();
    });
  }

  Future<void> _loadDashboard() async {
    final dashProvider = Provider.of<DashboardProvider>(context, listen: false);
    await dashProvider.fetchDashboardData();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final dashProvider = Provider.of<DashboardProvider>(context);
    final user = authProvider.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: _buildDrawer(context, user, authProvider),
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 34,
                height: 34,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, ${user?.name ?? 'Professional'}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Business Card Scanner',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
            tooltip: 'Refresh Stats',
            onPressed: _loadDashboard,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quick Scan Hero Card
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 172),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  image: const DecorationImage(
                    image: AssetImage('assets/images/hero_bg.png'),
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Scan Business Card',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Capture and extract contact info in seconds.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: () async {
                              try {
                                final images = await DocumentScannerHelper.scanCards(isBatch: false, pageLimit: 1);
                                if (images.isNotEmpty && context.mounted) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => OcrProcessingScreen(cardImageFile: images.first),
                                    ),
                                  );
                                }
                              } catch (e) {
                                final isCancelled = e.toString().toLowerCase().contains('cancel');
                                if (context.mounted && !isCancelled) {
                                  Helpers.showSnackBar(context, 'Document scanner error: $e', isError: true);
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.document_scanner, size: 16),
                            label: const Text('Start Scan', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Metric Stats Row
              Row(
                children: [
                  StatCard(
                    title: 'Cards Scanned',
                    value: dashProvider.stats.totalScannedCards.toString(),
                    icon: Icons.credit_card_outlined,
                    iconColor: AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Saved Contacts',
                    value: dashProvider.stats.totalContacts.toString(),
                    icon: Icons.people_outline,
                    iconColor: AppColors.success,
                  ),
                  const SizedBox(width: 10),
                  StatCard(
                    title: 'Companies',
                    value: dashProvider.stats.totalCompanies.toString(),
                    icon: Icons.business_outlined,
                    iconColor: AppColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Recent Contacts Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Contacts',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ContactListScreen()),
                      );
                    },
                    child: const Text(
                      'View All',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Recent Contacts List
              if (dashProvider.recentContacts.isEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.contacts_outlined, size: 36, color: AppColors.textMuted),
                      const SizedBox(height: 10),
                      const Text(
                        'No contacts saved yet',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Scan your first business card to build your contacts directory.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: dashProvider.recentContacts.length,
                  itemBuilder: (ctx, index) {
                    final ContactModel contact = dashProvider.recentContacts[index];
                    return ContactCard(
                      contact: contact,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ContactDetailsScreen(contact: contact),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, dynamic user, AuthProvider authProvider) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              color: AppColors.primary,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.brandBlue,
                    backgroundImage: (user?.avatarUrl != null &&
                            (user!.avatarUrl as String).isNotEmpty)
                        ? NetworkImage(user.avatarUrl as String)
                        : null,
                    child: (user?.avatarUrl == null ||
                            (user!.avatarUrl as String).isEmpty)
                        ? Text(
                            (user?.name ?? 'U').toString().isNotEmpty
                                ? (user!.name as String)[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'ScanX User',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_copy_outlined, color: AppColors.brandBlue),
                    title: const Text('Document Library (PDFs)', style: TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const DocumentLibraryScreen()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_2_rounded, color: AppColors.success),
                    title: const Text('QR Scan History', style: TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const QrHistoryScreen()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.contacts_outlined, color: AppColors.textSecondary),
                    title: const Text('Contacts Directory', style: TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ContactListScreen()),
                      );
                    },
                  ),
                  if (!authProvider.isAdmin) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.workspace_premium_outlined, color: AppColors.brandBlue),
                      title: const Text('My Subscription & Premium', style: TextStyle(fontWeight: FontWeight.w600)),
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SubscriptionDetailsScreen()),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.error),
              title: const Text(
                'Log Out',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: () async {
                Navigator.of(context).pop();
                await authProvider.logout();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrHubSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _qrActionCard(
          context: context,
          icon: Icons.qr_code_scanner_rounded,
          color: AppColors.brandBlue,
          title: 'Scan QR / Barcode',
          subtitle:
              'Live camera & gallery scanning for QR, vCard, Wi-Fi, UPI, URLs, and 1D/2D barcodes.',
          buttonText: 'Open Scanner',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const QrScannerScreen()),
          ),
        ),
        const SizedBox(height: 14),
        _qrActionCard(
          context: context,
          icon: Icons.qr_code_2_rounded,
          color: AppColors.success,
          title: 'Create QR Code',
          subtitle:
              'Generate custom QR codes for Contacts, Websites, Wi-Fi, Events, UPI, or secure Shareable Links.',
          buttonText: 'Create QR',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const QrGeneratorScreen()),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.history_rounded, color: AppColors.brandBlue),
                title: const Text('Scan History', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('View, search, and manage scanned codes'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const QrHistoryScreen()),
                ),
              ),
              const Divider(height: 1, indent: 56, color: AppColors.border),
              ListTile(
                leading: const Icon(Icons.link_rounded, color: AppColors.warning),
                title: const Text('Manage Shareable Links', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Track public & one-time links, expiry, or revoke'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const QrShareManagementScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _qrActionCard({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(onPressed: onTap, child: Text(buttonText)),
          ),
        ],
      ),
    );
  }
}

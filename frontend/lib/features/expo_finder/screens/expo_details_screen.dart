import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/providers/expo_provider.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';
import 'package:frontend/features/expo_finder/widgets/expo_status_badge.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/features/subscription/screens/premium_plans_screen.dart';
import 'package:frontend/shared/widgets/feature_lock_dialog.dart';

class ExpoDetailsScreen extends StatelessWidget {
  final ExpoModel expo;

  const ExpoDetailsScreen({super.key, required this.expo});

  static const String _unavailable = 'Information unavailable';

  String _valOrUnavailable(String raw) {
    final t = raw.trim();
    return t.isEmpty ? _unavailable : t;
  }

  void _openValidatedLink(BuildContext context, String rawUrl, String label) {
    final normalized = ExpoService.normalizeExternalUrl(rawUrl);
    if (!ExpoService.isValidExternalUrl(normalized)) {
      Helpers.showSnackBar(
        context,
        '$label link is unavailable or invalid.',
        isWarning: true,
      );
      return;
    }
    Helpers.launchWeb(context, normalized);
  }

  Future<void> _shareExpo(BuildContext context) async {
    final lines = <String>[
      expo.name,
      'Industry: ${expo.industry}',
      'Dates: ${expo.formattedDateRange} (${expo.timezone})',
      'Status: ${expo.liveStatus.name.toUpperCase()}',
      'Venue: ${expo.fullVenueAddress}',
      if (expo.organiserName.trim().isNotEmpty)
        'Organiser: ${expo.organiserName.trim()}',
      if (ExpoService.isValidExternalUrl(
          ExpoService.normalizeExternalUrl(expo.officialWebsite)))
        'Website: ${ExpoService.normalizeExternalUrl(expo.officialWebsite)}',
    ];
    final summary = lines.join('\n');

    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: summary));
      if (context.mounted) {
        Helpers.showSnackBar(
          context,
          'Expo details copied to clipboard for sharing!',
          isSuccess: true,
        );
      }
      return;
    }

    await Share.share(summary, subject: expo.name);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpoProvider>();
    final subProvider = context.watch<SubscriptionProvider>();
    final detailUnlocked = subProvider.hasFeature(
      SubscriptionProvider.featureExpoFinder,
    );
    final isSaved = provider.isSaved(expo.id);
    final reminderOn = provider.isReminderEnabled(expo.id);
    final attended = provider.isAttended(expo.id);
    final liveStatus = expo.liveStatus;

    final hasOfficialUrl = ExpoService.isValidExternalUrl(
      ExpoService.normalizeExternalUrl(expo.officialWebsite),
    );
    final hasSourceUrl = ExpoService.isValidExternalUrl(
      ExpoService.normalizeExternalUrl(expo.sourceUrl),
    );
    final hasVisitorUrl = ExpoService.isValidExternalUrl(
      ExpoService.normalizeExternalUrl(expo.visitorRegistrationUrl),
    );
    final hasExhibitorUrl = ExpoService.isValidExternalUrl(
      ExpoService.normalizeExternalUrl(expo.exhibitorRegistrationUrl),
    );
    final hasOrgWeb = ExpoService.isValidExternalUrl(
      ExpoService.normalizeExternalUrl(expo.organiserWebsite),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        toolbarHeight: 62,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Row(
          children: [
            AppHeaderIconButton(
              icon: AppIcons.back,
              size: 34,
              iconSize: 17,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Expo Details',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: AppHeaderIconButton(
              icon: AppIcons.share,
              size: 36,
              iconSize: 17,
              tooltip: 'Share Expo',
              onTap: () => _shareExpo(context),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: !detailUnlocked
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: const BoxDecoration(
                          color: AppColors.amberTint,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          LucideIcons.lock,
                          size: 28,
                          color: AppColors.amber,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Live Business Expo Detail Locked',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'View full expo schedule, venue address, organiser contact, registration links & Google Maps navigation.\n\nUpgrade to Starter (₹50/mo) or ScanX Pro (₹100/mo) to unlock this feature.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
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
                      TextButton.icon(
                        onPressed: subProvider.isLoading
                            ? null
                            : () => subProvider.fetchMySubscription(),
                        icon: const Icon(LucideIcons.refreshCw, size: 15),
                        label: Text(
                          subProvider.isLoading
                              ? 'Checking...'
                              : 'Refresh Status',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Hero Banner & Primary Header Card
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 190,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (ExpoService.resolveBannerUrl(expo, onWeb: kIsWeb)
                            .isNotEmpty)
                          Image.network(
                            ExpoService.resolveBannerUrl(expo, onWeb: kIsWeb),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _buildFallbackBanner(),
                          )
                        else
                          _buildFallbackBanner(),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.50),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 12,
                          left: 12,
                          child: ExpoStatusBadge(status: liveStatus),
                        ),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: ExpoVerifiedBadge(
                            status: expo.verificationStatus,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.blueTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            expo.industry,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          expo.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _valOrUnavailable(expo.description),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 4 Quick Action Tiles: Save, Reminder, Calendar, Attended
                        Row(
                          children: [
                            Expanded(
                              child: AppActionTile(
                                icon: AppIcons.bookmark,
                                label: isSaved ? 'Saved' : 'Save',
                                backgroundColor: isSaved
                                    ? AppColors.blueTint
                                    : AppColors.surfaceVariant,
                                foregroundColor: isSaved
                                    ? AppColors.brandBlue
                                    : AppColors.textSecondary,
                                onTap: () async {
                                  final subProvider =
                                      context.read<SubscriptionProvider>();
                                  if (!subProvider.hasFeature(
                                    SubscriptionProvider.featureExpoReminders,
                                  )) {
                                    FeatureLockDialog.show(
                                      context,
                                      featureKey: SubscriptionProvider
                                          .featureExpoReminders,
                                      featureName: 'Save Expos & Reminders',
                                      description:
                                          'Save expos, enable event reminders, and add dates to calendar.',
                                    );
                                    return;
                                  }
                                  try {
                                    final nowSaved =
                                        await provider.toggleSave(expo);
                                    if (context.mounted) {
                                      Helpers.showSnackBar(
                                        context,
                                        nowSaved
                                            ? 'Saved to My Saved Expos'
                                            : 'Removed from Saved Expos',
                                        isSuccess: nowSaved,
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      Helpers.showSnackBar(
                                        context,
                                        '$e',
                                        isError: true,
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AppActionTile(
                                icon: AppIcons.bell,
                                label: reminderOn ? 'Alert On' : 'Remind',
                                backgroundColor: reminderOn
                                    ? AppColors.amberTint
                                    : AppColors.surfaceVariant,
                                foregroundColor: reminderOn
                                    ? AppColors.amber
                                    : AppColors.textSecondary,
                                onTap: () async {
                                  final subProvider =
                                      context.read<SubscriptionProvider>();
                                  if (!subProvider.hasFeature(
                                    SubscriptionProvider.featureExpoReminders,
                                  )) {
                                    FeatureLockDialog.show(
                                      context,
                                      featureKey: SubscriptionProvider
                                          .featureExpoReminders,
                                      featureName: 'Save Expos & Reminders',
                                      description:
                                          'Save expos, enable event reminders, and add dates to calendar.',
                                    );
                                    return;
                                  }
                                  try {
                                    final enabled =
                                        await provider.toggleReminder(expo);
                                    if (context.mounted) {
                                      Helpers.showSnackBar(
                                        context,
                                        enabled
                                            ? 'Reminder enabled for ${expo.name}'
                                            : 'Reminder turned off',
                                        isSuccess: enabled,
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      Helpers.showSnackBar(
                                        context,
                                        '$e',
                                        isError: true,
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AppActionTile(
                                icon: AppIcons.calendarPlus,
                                label: 'Calendar',
                                backgroundColor: AppColors.purpleTint,
                                foregroundColor: AppColors.purple,
                                onTap: () {
                                  final subProvider =
                                      context.read<SubscriptionProvider>();
                                  if (!subProvider.hasFeature(
                                    SubscriptionProvider.featureExpoReminders,
                                  )) {
                                    FeatureLockDialog.show(
                                      context,
                                      featureKey: SubscriptionProvider
                                          .featureExpoReminders,
                                      featureName: 'Save Expos & Reminders',
                                      description:
                                          'Save expos, enable event reminders, and add dates to calendar.',
                                    );
                                    return;
                                  }
                                  Helpers.launchWeb(
                                    context,
                                    ExpoService.buildGoogleCalendarUrl(expo),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AppActionTile(
                                icon: AppIcons.checkCircle,
                                label: attended ? 'Attended' : 'Mark Visit',
                                backgroundColor: attended
                                    ? AppColors.greenTint
                                    : AppColors.surfaceVariant,
                                foregroundColor: attended
                                    ? AppColors.green
                                    : AppColors.textSecondary,
                                onTap: () async {
                                  final marked =
                                      await provider.toggleAttended(expo);
                                  if (context.mounted) {
                                    Helpers.showSnackBar(
                                      context,
                                      marked
                                          ? 'Marked as Attended Expo'
                                          : 'Removed from Attended Expos',
                                      isSuccess: marked,
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ScanX Contact Folder Synergy Card
            PressableScale(
              onTap: () async {
                final cp = context.read<ContactProvider>();
                final folderName = expo.city.trim().isNotEmpty
                    ? '${expo.name.split('–').first.trim()} (${expo.city.trim()})'
                    : expo.name.trim();
                await cp.addFolder(folderName);
                cp.setActiveFolder(folderName);
                if (context.mounted) {
                  Helpers.showSnackBar(
                    context,
                    'Expo Contact Folder "$folderName" ready for card scanning!',
                    isSuccess: true,
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.blueTint.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        AppIcons.folderPlus,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Prepare Contact Folder for This Expo',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Auto-organize scanned visitor & exhibitor cards under this event',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      AppIcons.next,
                      size: 16,
                      color: AppColors.brandBlue,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Schedule & Venue Card
            _buildSectionCard(
              title: 'SCHEDULE & VENUE',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow(
                    icon: AppIcons.calendar,
                    label: 'Start Date',
                    value: DateFormat('EEEE, dd MMM yyyy').format(expo.startDate),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.calendar,
                    label: 'End Date',
                    value: DateFormat('EEEE, dd MMM yyyy').format(expo.endDate),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.website,
                    label: 'Event Timezone',
                    value: expo.timezone,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: AppColors.borderLight),
                  ),
                  _buildInfoRow(
                    icon: AppIcons.building,
                    label: 'Venue Name',
                    value: _valOrUnavailable(expo.venueName),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.mapPin,
                    label: 'Complete Address',
                    value: expo.fullVenueAddress,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openValidatedLink(
                        context,
                        ExpoService.buildGoogleMapsUrl(expo),
                        'Google Maps',
                      ),
                      icon: const Icon(AppIcons.mapPin, size: 16),
                      label: const Text('Navigate in Google Maps'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Visitor & Exhibitor Registration (Separate from Live Status)
            _buildSectionCard(
              title: 'REGISTRATION & PARTICIPATION',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Visitor Registration
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Visitor Registration',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      ExpoRegistrationBadge(
                        status: expo.visitorRegistrationStatus,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (hasVisitorUrl && expo.isVerified)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _openValidatedLink(
                          context,
                          expo.visitorRegistrationUrl,
                          'Visitor Registration',
                        ),
                        icon: const Icon(AppIcons.profile, size: 15),
                        label: const Text('Open Visitor Registration'),
                      ),
                    )
                  else
                    Text(
                      hasVisitorUrl
                          ? 'Link pending source verification'
                          : 'Registration link: $_unavailable',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.borderLight),
                  ),

                  // Exhibitor Registration
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Exhibitor Stall Application',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      ExpoRegistrationBadge(
                        status: expo.exhibitorRegistrationStatus,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (hasExhibitorUrl && expo.isVerified)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openValidatedLink(
                          context,
                          expo.exhibitorRegistrationUrl,
                          'Exhibitor Application',
                        ),
                        icon: const Icon(AppIcons.building, size: 15),
                        label: const Text('Open Exhibitor Application'),
                      ),
                    )
                  else
                    Text(
                      hasExhibitorUrl
                          ? 'Application link pending verification'
                          : 'Application link: $_unavailable',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.borderLight),
                  ),

                  _buildInfoRow(
                    icon: AppIcons.creditCard,
                    label: 'Entry Fees',
                    value: _valOrUnavailable(expo.entryFee),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.users,
                    label: 'Eligibility',
                    value: _valOrUnavailable(expo.eligibility),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.layers,
                    label: 'Participating Exhibitors',
                    value: _valOrUnavailable(expo.exhibitorsInfo),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 4. Organiser & Official Verification Source Card
            _buildSectionCard(
              title: 'ORGANISER & OFFICIAL SOURCE',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow(
                    icon: AppIcons.building,
                    label: 'Organiser',
                    value: _valOrUnavailable(expo.organiserName),
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.website,
                    label: 'Organiser Website',
                    value: hasOrgWeb ? expo.organiserWebsite.trim() : _unavailable,
                    onTap: hasOrgWeb
                        ? () => _openValidatedLink(
                              context,
                              expo.organiserWebsite,
                              'Organiser Website',
                            )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.email,
                    label: 'Organiser Email',
                    value: _valOrUnavailable(expo.organiserEmail),
                    onTap: expo.organiserEmail.trim().isNotEmpty
                        ? () =>
                            Helpers.launchEmail(context, expo.organiserEmail)
                        : null,
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.phone,
                    label: 'Organiser Phone',
                    value: _valOrUnavailable(expo.organiserPhone),
                    onTap: expo.organiserPhone.trim().isNotEmpty
                        ? () => Helpers.launchCall(context, expo.organiserPhone)
                        : null,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: AppColors.borderLight),
                  ),
                  _buildInfoRow(
                    icon: AppIcons.shieldCheck,
                    label: 'Source URL',
                    value: hasSourceUrl ? expo.sourceUrl.trim() : _unavailable,
                    onTap: hasSourceUrl
                        ? () => _openValidatedLink(
                              context,
                              expo.sourceUrl,
                              'Source URL',
                            )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  _buildInfoRow(
                    icon: AppIcons.refresh,
                    label: 'Last Verified',
                    value: expo.lastVerifiedAt != null
                        ? DateFormat('dd MMM yyyy, hh:mm a')
                            .format(expo.lastVerifiedAt!.toLocal())
                        : 'Not yet verified',
                  ),
                  if (hasOfficialUrl) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _openValidatedLink(
                          context,
                          expo.officialWebsite,
                          'Official Event Website',
                        ),
                        icon: const Icon(AppIcons.website, size: 15),
                        label: const Text('Visit Official Event Website'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackBanner() {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: Center(
        child: Icon(
          AppIcons.building,
          size: 56,
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
    );
  }

  Widget _buildSectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    final isUnavailable = value == _unavailable;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: AppColors.textMuted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isUnavailable ? FontWeight.w500 : FontWeight.w600,
                    fontStyle:
                        isUnavailable ? FontStyle.italic : FontStyle.normal,
                    color: onTap != null
                        ? AppColors.brandBlue
                        : isUnavailable
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

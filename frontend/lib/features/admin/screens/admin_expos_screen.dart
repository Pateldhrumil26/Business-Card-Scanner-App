import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/providers/expo_provider.dart';
import 'package:frontend/features/expo_finder/screens/expo_details_screen.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';
import 'package:frontend/features/expo_finder/widgets/expo_status_badge.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/stat_card.dart';

class AdminExposScreen extends StatefulWidget {
  const AdminExposScreen({super.key});

  @override
  State<AdminExposScreen> createState() => _AdminExposScreenState();
}

class _AdminExposScreenState extends State<AdminExposScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _filter = 'all'; // 'all' | 'published' | 'draft' | 'unverified'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExpoProvider>().fetchAdminExpos();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(ExpoProvider provider, ExpoModel expo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expo?'),
        content: Text(
          'Permanently delete "${expo.name}"? This also removes saved bookmarks for this event.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await provider.adminDeleteExpo(expo.id);
        if (mounted) {
          Helpers.showSnackBar(context, 'Expo deleted', isSuccess: true);
        }
      } catch (e) {
        if (mounted) {
          Helpers.showSnackBar(context, 'Delete failed: $e', isError: true);
        }
      }
    }
  }

  Future<void> _openEditor({ExpoModel? existing}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _AdminExpoFormScreen(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpoProvider>();
    final stats = provider.adminStats;
    final q = _searchCtrl.text.trim().toLowerCase();

    final list = provider.adminExpos.where((e) {
      if (_filter == 'published' && !e.isPublished) return false;
      if (_filter == 'draft' && e.isPublished) return false;
      if (_filter == 'unverified' && e.isVerified) return false;
      if (q.isNotEmpty) {
        return e.name.toLowerCase().contains(q) ||
            e.city.toLowerCase().contains(q) ||
            e.country.toLowerCase().contains(q) ||
            e.industry.toLowerCase().contains(q) ||
            e.organiserName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Expo Management'),
        actions: [
          Center(
            child: AppPillButton(
              icon: LucideIcons.sparkles,
              label: provider.isSyncingMarket ? 'Syncing...' : 'Auto-Sync',
              isLoading: provider.isSyncingMarket,
              backgroundColor: AppColors.greenTint,
              foregroundColor: const Color(0xFF047857),
              onTap: () async {
                try {
                  final count = await provider.adminAutoSyncLiveExpos();
                  if (context.mounted) {
                    Helpers.showSnackBar(
                      context,
                      count > 0
                          ? 'Synced $count live India expo(s) from official calendars!'
                          : 'All India expos are already up to date.',
                      isSuccess: true,
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    Helpers.showSnackBar(
                      context,
                      e.toString().replaceFirst('Exception: ', ''),
                      isWarning: true,
                    );
                  }
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            tooltip: 'Refresh Expos',
            onPressed: () => provider.fetchAdminExpos(),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: ElevatedButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(LucideIcons.calendarPlus, size: 15),
                label: const Text('Add Expo'),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchAdminExpos(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // KPI Row: Saved Expo & Verification Stats
            Row(
              children: [
                StatCard(
                  title: 'Total Expos',
                  value: stats.totalExpos.toString(),
                  icon: LucideIcons.calendar,
                  iconColor: AppColors.brandBlue,
                  iconBgColor: AppColors.blueTint,
                ),
                const SizedBox(width: 10),
                StatCard(
                  title: 'Verified',
                  value: '${stats.verifiedExpos}/${stats.publishedExpos}',
                  icon: LucideIcons.shieldCheck,
                  iconColor: AppColors.green,
                  iconBgColor: AppColors.greenTint,
                ),
                const SizedBox(width: 10),
                StatCard(
                  title: 'User Saves',
                  value: stats.totalSaves.toString(),
                  icon: LucideIcons.bookmark,
                  iconColor: AppColors.purple,
                  iconBgColor: AppColors.purpleTint,
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (provider.adminError != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.dangerBorder),
                ),
                child: Text(
                  provider.adminError!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                ),
              ),

            // Search + Status Filters
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search managed expos by name, city, organiser...',
                prefixIcon: const Icon(LucideIcons.search, size: 17),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('all', 'All (${provider.adminExpos.length})'),
                  const SizedBox(width: 8),
                  _filterChip('published', 'Published'),
                  const SizedBox(width: 8),
                  _filterChip('draft', 'Unpublished Drafts'),
                  const SizedBox(width: 8),
                  _filterChip('unverified', 'Needs Verification'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (provider.isLoadingAdmin && provider.adminExpos.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (list.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  children: [
                    Icon(
                      LucideIcons.calendar,
                      size: 32,
                      color: AppColors.textMuted,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No expo records found',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...list.map((expo) {
                final saveCount = stats.saveCountsByExpo[expo.id] ?? 0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ExpoStatusBadge(
                            status: expo.liveStatus,
                            compact: true,
                          ),
                          ExpoVerifiedBadge(status: expo.verificationStatus),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: expo.isPublished
                                  ? AppColors.blueTint
                                  : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              expo.isPublished ? 'Published' : 'Draft',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: expo.isPublished
                                    ? AppColors.brandBlue
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.purpleTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$saveCount saved',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.purple,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        expo.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${expo.industry} • ${expo.formattedDateRange} (${expo.timezone})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        expo.fullVenueAddress,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (expo.lastVerifiedAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Last verified: ${DateFormat('dd MMM yyyy, hh:mm a').format(expo.lastVerifiedAt!.toLocal())}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: AppColors.borderLight),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ExpoDetailsScreen(expo: expo),
                              ),
                            ),
                            icon: const Icon(LucideIcons.eye, size: 14),
                            label: const Text('Preview'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openEditor(existing: expo),
                            icon: const Icon(LucideIcons.pencil, size: 14),
                            label: const Text('Edit'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await provider.adminTogglePublished(expo);
                              if (context.mounted) {
                                Helpers.showSnackBar(
                                  context,
                                  expo.isPublished
                                      ? 'Unpublished expo'
                                      : 'Published expo live',
                                  isSuccess: true,
                                );
                              }
                            },
                            icon: Icon(
                              expo.isPublished
                                  ? LucideIcons.eyeOff
                                  : LucideIcons.globe,
                              size: 14,
                            ),
                            label: Text(
                              expo.isPublished ? 'Unpublish' : 'Publish',
                            ),
                          ),
                          if (!expo.isVerified)
                            ElevatedButton.icon(
                              onPressed: () async {
                                await provider.adminMarkVerified(expo);
                                if (context.mounted) {
                                  Helpers.showSnackBar(
                                    context,
                                    'Marked "${expo.name}" as Verified!',
                                    isSuccess: true,
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.green,
                              ),
                              icon: const Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                              ),
                              label: const Text('Verify'),
                            ),
                          IconButton(
                            onPressed: () => _confirmDelete(provider, expo),
                            icon: const Icon(
                              LucideIcons.trash2,
                              color: AppColors.error,
                              size: 17,
                            ),
                            tooltip: 'Delete Expo',
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final sel = _filter == key;
    return GestureDetector(
      onTap: () => setState(() => _filter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? AppColors.brandBlue : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: sel ? AppColors.brandBlue : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: sel ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _AdminExpoFormScreen extends StatefulWidget {
  final ExpoModel? existing;

  const _AdminExpoFormScreen({this.existing});

  @override
  State<_AdminExpoFormScreen> createState() => _AdminExpoFormScreenState();
}

class _AdminExpoFormScreenState extends State<_AdminExpoFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _bannerUrlCtrl;
  late final TextEditingController _venueCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _countryCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _orgNameCtrl;
  late final TextEditingController _orgWebCtrl;
  late final TextEditingController _orgEmailCtrl;
  late final TextEditingController _orgPhoneCtrl;
  late final TextEditingController _visitorUrlCtrl;
  late final TextEditingController _exhibitorUrlCtrl;
  late final TextEditingController _feeCtrl;
  late final TextEditingController _eligibilityCtrl;
  late final TextEditingController _exhibitorsInfoCtrl;
  late final TextEditingController _officialWebCtrl;
  late final TextEditingController _sourceUrlCtrl;

  late String _industry;
  late String _timezone;
  late DateTime _startDate;
  late DateTime _endDate;
  late ExpoRegistrationStatus _visitorRegStatus;
  late ExpoRegistrationStatus _exhibitorRegStatus;
  late ExpoVerificationStatus _verificationStatus;
  late bool _isPublished;
  late bool _isFeatured;

  bool _isUploadingBanner = false;
  bool _isVerifyingSource = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final now = DateTime.now().toUtc();
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _bannerUrlCtrl = TextEditingController(text: e?.bannerUrl ?? '');
    _venueCtrl = TextEditingController(text: e?.venueName ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _cityCtrl = TextEditingController(text: e?.city ?? '');
    _stateCtrl = TextEditingController(text: e?.state ?? '');
    _countryCtrl = TextEditingController(text: e?.country ?? 'India');
    _latCtrl = TextEditingController(
      text: e?.latitude != null ? e!.latitude.toString() : '',
    );
    _lngCtrl = TextEditingController(
      text: e?.longitude != null ? e!.longitude.toString() : '',
    );
    _orgNameCtrl = TextEditingController(text: e?.organiserName ?? '');
    _orgWebCtrl = TextEditingController(text: e?.organiserWebsite ?? '');
    _orgEmailCtrl = TextEditingController(text: e?.organiserEmail ?? '');
    _orgPhoneCtrl = TextEditingController(text: e?.organiserPhone ?? '');
    _visitorUrlCtrl =
        TextEditingController(text: e?.visitorRegistrationUrl ?? '');
    _exhibitorUrlCtrl =
        TextEditingController(text: e?.exhibitorRegistrationUrl ?? '');
    _feeCtrl = TextEditingController(text: e?.entryFee ?? '');
    _eligibilityCtrl = TextEditingController(text: e?.eligibility ?? '');
    _exhibitorsInfoCtrl = TextEditingController(text: e?.exhibitorsInfo ?? '');
    _officialWebCtrl = TextEditingController(text: e?.officialWebsite ?? '');
    _sourceUrlCtrl = TextEditingController(text: e?.sourceUrl ?? '');

    final validIndustries = ExpoProvider.defaultIndustries
        .where((i) => i != 'All Industries')
        .toList();
    _industry = (e != null && validIndustries.contains(e.industry))
        ? e.industry
        : validIndustries.first;
    _timezone = (e != null &&
            ExpoTimezoneHelper.supportedTimezones.contains(e.timezone))
        ? e.timezone
        : 'Asia/Kolkata';
    _startDate = e?.startDate ?? DateTime.utc(now.year, now.month, now.day + 7);
    _endDate = e?.endDate ?? DateTime.utc(now.year, now.month, now.day + 9);
    _visitorRegStatus =
        e?.visitorRegistrationStatus ?? ExpoRegistrationStatus.unknown;
    _exhibitorRegStatus =
        e?.exhibitorRegistrationStatus ?? ExpoRegistrationStatus.unknown;
    _verificationStatus =
        e?.verificationStatus ?? ExpoVerificationStatus.verified;
    _isPublished = e?.isPublished ?? true;
    _isFeatured = e?.isFeatured ?? false;
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _descCtrl,
      _bannerUrlCtrl,
      _venueCtrl,
      _addressCtrl,
      _cityCtrl,
      _stateCtrl,
      _countryCtrl,
      _latCtrl,
      _lngCtrl,
      _orgNameCtrl,
      _orgWebCtrl,
      _orgEmailCtrl,
      _orgPhoneCtrl,
      _visitorUrlCtrl,
      _exhibitorUrlCtrl,
      _feeCtrl,
      _eligibilityCtrl,
      _exhibitorsInfoCtrl,
      _officialWebCtrl,
      _sourceUrlCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _optionalUrlValidator(String? val) {
    if (val == null || val.trim().isEmpty) return null;
    final norm = ExpoService.normalizeExternalUrl(val);
    if (!ExpoService.isValidExternalUrl(norm)) {
      return 'Enter a valid https:// URL';
    }
    return null;
  }

  Future<void> _pickAndUploadBanner() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() => _isUploadingBanner = true);
    try {
      final bytes = await file.readAsBytes();
      final publicUrl = await ExpoService.uploadExpoBanner(
        bytes: bytes,
        fileName: file.name,
      );
      if (mounted) {
        setState(() => _bannerUrlCtrl.text = publicUrl);
        Helpers.showSnackBar(context, 'Expo banner uploaded!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          'Banner upload failed: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingBanner = false);
    }
  }

  Future<void> _fetchFromSourceUrl() async {
    final raw = _sourceUrlCtrl.text.trim();
    if (raw.isEmpty) {
      Helpers.showSnackBar(
        context,
        'Enter an official Source URL first to auto-verify.',
        isWarning: true,
      );
      return;
    }
    setState(() => _isVerifyingSource = true);
    try {
      final res = await ExpoService.verifyAndExtractFromUrl(raw);
      if (!mounted) return;
      final extracted = res?['extracted'];
      if (extracted is Map) {
        setState(() {
          if ((extracted['name'] ?? '').toString().isNotEmpty) {
            _nameCtrl.text = extracted['name'].toString();
          }
          if ((extracted['description'] ?? '').toString().isNotEmpty) {
            _descCtrl.text = extracted['description'].toString();
          }
          if ((extracted['banner_url'] ?? '').toString().isNotEmpty) {
            _bannerUrlCtrl.text = extracted['banner_url'].toString();
          }
          if ((extracted['venue_name'] ?? '').toString().isNotEmpty) {
            _venueCtrl.text = extracted['venue_name'].toString();
          }
          if ((extracted['address'] ?? '').toString().isNotEmpty) {
            _addressCtrl.text = extracted['address'].toString();
          }
          if ((extracted['city'] ?? '').toString().isNotEmpty) {
            _cityCtrl.text = extracted['city'].toString();
          }
          if ((extracted['state'] ?? '').toString().isNotEmpty) {
            _stateCtrl.text = extracted['state'].toString();
          }
          if ((extracted['country'] ?? '').toString().isNotEmpty) {
            _countryCtrl.text = extracted['country'].toString();
          }
          if ((extracted['organiser_name'] ?? '').toString().isNotEmpty) {
            _orgNameCtrl.text = extracted['organiser_name'].toString();
          }
          if ((extracted['organiser_website'] ?? '').toString().isNotEmpty) {
            _orgWebCtrl.text = extracted['organiser_website'].toString();
          }
          if ((extracted['official_website'] ?? '').toString().isNotEmpty) {
            _officialWebCtrl.text = extracted['official_website'].toString();
          }
          final s = DateTime.tryParse(
              (extracted['start_date'] ?? '').toString());
          final e =
              DateTime.tryParse((extracted['end_date'] ?? '').toString());
          if (s != null) _startDate = DateTime.utc(s.year, s.month, s.day);
          if (e != null) _endDate = DateTime.utc(e.year, e.month, e.day);
          _verificationStatus = ExpoVerificationStatus.verified;
        });
        Helpers.showSnackBar(
          context,
          'Verified structured event metadata imported!',
          isSuccess: true,
        );
      } else {
        Helpers.showSnackBar(
          context,
          res?['message']?.toString() ??
              'Official site reachable. Complete remaining fields manually.',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isWarning: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isVerifyingSource = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate.isBefore(_startDate)) {
      Helpers.showSnackBar(
        context,
        'End date cannot be earlier than start date.',
        isError: true,
      );
      return;
    }

    String cleanUrl(TextEditingController c) =>
        c.text.trim().isEmpty ? '' : ExpoService.normalizeExternalUrl(c.text);

    final draft = ExpoModel(
      id: widget.existing?.id ?? '',
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      industry: _industry,
      bannerUrl: cleanUrl(_bannerUrlCtrl),
      startDate: _startDate,
      endDate: _endDate,
      timezone: _timezone,
      venueName: _venueCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      state: _stateCtrl.text.trim(),
      country: _countryCtrl.text.trim(),
      latitude: double.tryParse(_latCtrl.text.trim()),
      longitude: double.tryParse(_lngCtrl.text.trim()),
      organiserName: _orgNameCtrl.text.trim(),
      organiserWebsite: cleanUrl(_orgWebCtrl),
      organiserEmail: _orgEmailCtrl.text.trim(),
      organiserPhone: _orgPhoneCtrl.text.trim(),
      visitorRegistrationStatus: _visitorRegStatus,
      visitorRegistrationUrl: cleanUrl(_visitorUrlCtrl),
      exhibitorRegistrationStatus: _exhibitorRegStatus,
      exhibitorRegistrationUrl: cleanUrl(_exhibitorUrlCtrl),
      entryFee: _feeCtrl.text.trim(),
      eligibility: _eligibilityCtrl.text.trim(),
      exhibitorsInfo: _exhibitorsInfoCtrl.text.trim(),
      officialWebsite: cleanUrl(_officialWebCtrl),
      sourceUrl: cleanUrl(_sourceUrlCtrl),
      verificationStatus: _verificationStatus,
      isPublished: _isPublished,
      isFeatured: _isFeatured,
      lastVerifiedAt: _verificationStatus == ExpoVerificationStatus.verified
          ? DateTime.now().toUtc()
          : widget.existing?.lastVerifiedAt,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final provider = context.read<ExpoProvider>();
    try {
      if (widget.existing == null) {
        await provider.adminCreateExpo(draft);
      } else {
        await provider.adminUpdateExpo(widget.existing!.id, draft);
      }
      if (mounted) {
        Helpers.showSnackBar(
          context,
          widget.existing == null ? 'Expo created!' : 'Expo updated!',
          isSuccess: true,
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMutating = context.watch<ExpoProvider>().isMutatingAdmin;
    final industries = ExpoProvider.defaultIndustries
        .where((i) => i != 'All Industries')
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add Business Expo' : 'Edit Expo'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: ElevatedButton(
                onPressed: isMutating ? null : _save,
                child: Text(isMutating ? 'Saving...' : 'Save Expo'),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Source URL Auto-Verification Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Official Source Verification',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Paste an official organiser/event URL to verify reachability and import structured schema.org/Event data.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _sourceUrlCtrl,
                          validator: _optionalUrlValidator,
                          decoration: const InputDecoration(
                            labelText: 'Source URL (https://...)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _isVerifyingSource ? null : _fetchFromSourceUrl,
                        icon: _isVerifyingSource
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(LucideIcons.shieldCheck, size: 15),
                        label: const Text('Verify'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Core Expo Info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Expo name is required' : null,
                    decoration: const InputDecoration(labelText: 'Expo Name *'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _industry,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Industry *'),
                    items: industries
                        .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _industry = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Event Description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _bannerUrlCtrl,
                          validator: _optionalUrlValidator,
                          decoration: const InputDecoration(
                            labelText: 'Banner Image URL',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            _isUploadingBanner ? null : _pickAndUploadBanner,
                        icon: const Icon(LucideIcons.camera, size: 15),
                        label: Text(
                          _isUploadingBanner ? 'Uploading...' : 'Upload',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Dates & Timezone
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _datePickerTile(
                          label: 'Start Date *',
                          date: _startDate,
                          onPick: (d) => setState(() {
                            _startDate = d;
                            if (_endDate.isBefore(_startDate)) {
                              _endDate = _startDate;
                            }
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _datePickerTile(
                          label: 'End Date *',
                          date: _endDate,
                          onPick: (d) => setState(() => _endDate = d),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _timezone,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Event Timezone *',
                    ),
                    items: ExpoTimezoneHelper.supportedTimezones
                        .map((tz) => DropdownMenuItem(value: tz, child: Text(tz)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _timezone = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Venue & Coordinates
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  TextFormField(
                    controller: _venueCtrl,
                    decoration: const InputDecoration(labelText: 'Venue Name'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    decoration: const InputDecoration(labelText: 'Street Address'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityCtrl,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'City required'
                              : null,
                          decoration: const InputDecoration(labelText: 'City *'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _stateCtrl,
                          decoration: const InputDecoration(labelText: 'State'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _countryCtrl,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Country required'
                        : null,
                    decoration: const InputDecoration(labelText: 'Country *'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _latCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Latitude (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _lngCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Longitude (optional)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Registration, Fees & Organiser
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  DropdownButtonFormField<ExpoRegistrationStatus>(
                    initialValue: _visitorRegStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Visitor Registration Status',
                    ),
                    items: ExpoRegistrationStatus.values
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(ExpoModel.regStatusLabel(s)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _visitorRegStatus = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _visitorUrlCtrl,
                    validator: _optionalUrlValidator,
                    decoration: const InputDecoration(
                      labelText: 'Visitor Registration Link',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ExpoRegistrationStatus>(
                    initialValue: _exhibitorRegStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Exhibitor Registration Status',
                    ),
                    items: ExpoRegistrationStatus.values
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(ExpoModel.regStatusLabel(s)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _exhibitorRegStatus = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _exhibitorUrlCtrl,
                    validator: _optionalUrlValidator,
                    decoration: const InputDecoration(
                      labelText: 'Exhibitor Application Link',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _feeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Entry Fee (leave blank if unverified)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _eligibilityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Eligibility Details',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _exhibitorsInfoCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Participating Exhibitors (verified only)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _orgNameCtrl,
                    decoration: const InputDecoration(labelText: 'Organiser Name'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _orgWebCtrl,
                    validator: _optionalUrlValidator,
                    decoration: const InputDecoration(
                      labelText: 'Organiser Website',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _orgEmailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Organiser Email',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _orgPhoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Organiser Phone',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _officialWebCtrl,
                    validator: _optionalUrlValidator,
                    decoration: const InputDecoration(
                      labelText: 'Official Event Website',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ExpoVerificationStatus>(
                    initialValue: _verificationStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Verification Status',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: ExpoVerificationStatus.verified,
                        child: Text('Verified'),
                      ),
                      DropdownMenuItem(
                        value: ExpoVerificationStatus.pending,
                        child: Text('Pending Review'),
                      ),
                      DropdownMenuItem(
                        value: ExpoVerificationStatus.unverified,
                        child: Text('Unverified'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _verificationStatus = v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Publish Live to ScanX Users'),
                    value: _isPublished,
                    onChanged: (v) => setState(() => _isPublished = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Feature in Popular Spotlight'),
                    value: _isFeatured,
                    onChanged: (v) => setState(() => _isFeatured = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  Widget _datePickerTile({
    required String label,
    required DateTime date,
    required ValueChanged<DateTime> onPick,
  }) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime(date.year, date.month, date.day),
          firstDate: DateTime(2024),
          lastDate: DateTime(2032),
        );
        if (picked != null) {
          onPick(DateTime.utc(picked.year, picked.month, picked.day));
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(
          DateFormat('dd MMM yyyy').format(date),
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

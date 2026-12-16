import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/providers/expo_provider.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';
import 'package:frontend/features/expo_finder/widgets/expo_card.dart';
import 'package:frontend/features/expo_finder/widgets/expo_map_view.dart';
import 'package:frontend/features/expo_finder/widgets/expo_status_badge.dart';
import 'package:frontend/features/expo_finder/screens/expo_details_screen.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/widgets/feature_lock_dialog.dart';

class ExpoFinderScreen extends StatefulWidget {
  const ExpoFinderScreen({super.key});

  @override
  State<ExpoFinderScreen> createState() => _ExpoFinderScreenState();
}

class _ExpoFinderScreenState extends State<ExpoFinderScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final PageController _featuredPageCtrl = PageController(viewportFraction: 0.90);
  int _featuredPageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<ExpoProvider>();
      await provider.initAutoLiveSync();
    });
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
          _scrollCtrl.position.maxScrollExtent - 220) {
        context.read<ExpoProvider>().loadMore();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<ExpoProvider>().checkAndSyncLiveMarketExpos();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    _featuredPageCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDetails(ExpoModel expo) async {
    final subProvider = context.read<SubscriptionProvider>();
    if (!subProvider.hasLoaded) {
      await subProvider.fetchMySubscription();
      if (!mounted) return;
    }
    if (!subProvider.hasFeature(SubscriptionProvider.featureExpoFinder)) {
      FeatureLockDialog.show(
        context,
        featureKey: SubscriptionProvider.featureExpoFinder,
        featureName: 'Live Business Expo Detail',
        description:
            'View full expo schedule, venue address, organiser contact, registration links & Google Maps navigation.',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExpoDetailsScreen(expo: expo)),
    );
  }

  Future<String?> _showOptionPickerSheet({
    required BuildContext context,
    required String title,
    required List<String> options,
    required String selectedValue,
    required String allOptionLabel,
    required IconData itemIcon,
    required IconData allIcon,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.borderLight),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: options.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    final opt = options[idx];
                    final isSel = opt == selectedValue;
                    return InkWell(
                      onTap: () => Navigator.of(sheetCtx).pop(opt),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSel
                              ? AppColors.blueTint
                              : AppColors.surfaceVariant.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel
                                ? AppColors.brandBlue
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              opt == allOptionLabel ? allIcon : itemIcon,
                              size: 16,
                              color: isSel
                                  ? AppColors.brandBlue
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                opt,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight:
                                      isSel ? FontWeight.w700 : FontWeight.w500,
                                  color: isSel
                                      ? AppColors.brandBlue
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isSel)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: AppColors.brandBlue,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAdvancedFilterSheet(ExpoProvider provider) {
    String selectedIndustry = provider.selectedIndustry;
    final states = provider.availableStates;
    final allCities = provider.availableCitiesForState('All States');
    final initialLoc = provider.locationQuery.trim();
    String selectedState = 'All States';
    String selectedCity = 'All Cities';
    if (initialLoc.isNotEmpty) {
      final matchedState = states.firstWhere(
        (s) => s != 'All States' && s.toLowerCase() == initialLoc.toLowerCase(),
        orElse: () => '',
      );
      if (matchedState.isNotEmpty) {
        selectedState = matchedState;
      } else {
        final matchedCity = allCities.firstWhere(
          (c) => c != 'All Cities' && c.toLowerCase() == initialLoc.toLowerCase(),
          orElse: () => '',
        );
        if (matchedCity.isNotEmpty) {
          selectedCity = matchedCity;
          final st = provider.resolveStateForCity(matchedCity);
          if (st.isNotEmpty) selectedState = st;
        }
      }
    }
    DateTimeRange? pickedRange = provider.dateRange;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x730F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 22,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter Business Expos',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _searchCtrl.clear();
                            provider.clearAllFilters();
                          },
                          child: const Text('Reset All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Industry Selector (Enhanced Sheet Picker)
                    const Text(
                      'Industry Sector',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final chosen = await showModalBottomSheet<String>(
                          context: ctx,
                          isScrollControlled: true,
                          backgroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(22),
                            ),
                          ),
                          builder: (sheetCtx) {
                            final industries = provider.availableIndustries;
                            return SafeArea(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight:
                                      MediaQuery.of(sheetCtx).size.height * 0.65,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(height: 10),
                                    Container(
                                      width: 40,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: AppColors.border,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        14,
                                        12,
                                        8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'Select Industry Sector',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                Navigator.of(sheetCtx).pop(),
                                            icon: const Icon(
                                              LucideIcons.x,
                                              size: 18,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Divider(
                                      height: 1,
                                      color: AppColors.borderLight,
                                    ),
                                    Flexible(
                                      child: ListView.separated(
                                        shrinkWrap: true,
                                        padding: const EdgeInsets.all(12),
                                        itemCount: industries.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 6),
                                        itemBuilder: (_, idx) {
                                          final ind = industries[idx];
                                          final isSel = ind == selectedIndustry;
                                          return InkWell(
                                            onTap: () => Navigator.of(sheetCtx)
                                                .pop(ind),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isSel
                                                    ? AppColors.blueTint
                                                    : AppColors.surfaceVariant
                                                        .withValues(alpha: 0.45),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: isSel
                                                      ? AppColors.brandBlue
                                                      : AppColors.borderLight,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    ind == 'All Industries'
                                                        ? LucideIcons.layers
                                                        : LucideIcons.briefcase,
                                                    size: 16,
                                                    color: isSel
                                                        ? AppColors.brandBlue
                                                        : AppColors.textSecondary,
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Text(
                                                      ind,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight: isSel
                                                            ? FontWeight.w700
                                                            : FontWeight.w500,
                                                        color: isSel
                                                            ? AppColors.brandBlue
                                                            : AppColors.textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isSel)
                                                    const Icon(
                                                      Icons.check_circle_rounded,
                                                      size: 18,
                                                      color: AppColors.brandBlue,
                                                    ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                        if (chosen != null) {
                          setModalState(() => selectedIndustry = chosen);
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.briefcase,
                              size: 16,
                              color: AppColors.brandBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                selectedIndustry,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronDown,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Indian State & City Dropdowns (only locations with active expos)
                    const Text(
                      'Indian State',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final chosen = await _showOptionPickerSheet(
                          context: ctx,
                          title: 'Select Indian State',
                          options: states,
                          selectedValue: selectedState,
                          allOptionLabel: 'All States',
                          itemIcon: LucideIcons.map,
                          allIcon: LucideIcons.globe,
                        );
                        if (chosen != null) {
                          setModalState(() {
                            selectedState = chosen;
                            final validCities =
                                provider.availableCitiesForState(selectedState);
                            if (!validCities.contains(selectedCity)) {
                              selectedCity = 'All Cities';
                            }
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.map,
                              size: 16,
                              color: AppColors.brandBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                selectedState,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronDown,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    const Text(
                      'Indian City',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final cityOptions =
                            provider.availableCitiesForState(selectedState);
                        final chosen = await _showOptionPickerSheet(
                          context: ctx,
                          title: 'Select Indian City',
                          options: cityOptions,
                          selectedValue: selectedCity,
                          allOptionLabel: 'All Cities',
                          itemIcon: LucideIcons.mapPin,
                          allIcon: LucideIcons.layers,
                        );
                        if (chosen != null) {
                          setModalState(() {
                            selectedCity = chosen;
                            if (chosen != 'All Cities' &&
                                selectedState == 'All States') {
                              final st = provider.resolveStateForCity(chosen);
                              if (st.isNotEmpty) selectedState = st;
                            }
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.mapPin,
                              size: 16,
                              color: AppColors.brandBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                selectedCity,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronDown,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Event Date Range
                    const Text(
                      'Event Date Window',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final range = await _showCompactDateRangeDialog(
                          ctx,
                          initialRange: pickedRange,
                        );
                        if (range != null) {
                          setModalState(() => pickedRange = range);
                        }
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.calendar,
                              size: 16,
                              color: AppColors.brandBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                pickedRange == null
                                    ? 'Any event date'
                                    : '${DateFormat('dd MMM yyyy').format(pickedRange!.start)} – ${DateFormat('dd MMM yyyy').format(pickedRange!.end)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: pickedRange == null
                                      ? AppColors.textMuted
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (pickedRange != null)
                              GestureDetector(
                                onTap: () =>
                                    setModalState(() => pickedRange = null),
                                child: const Icon(
                                  LucideIcons.x,
                                  size: 16,
                                  color: AppColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        final resolvedLocation = selectedCity != 'All Cities'
                            ? selectedCity
                            : (selectedState != 'All States'
                                ? selectedState
                                : '');
                        provider.applySecondaryFilters(
                          industry: selectedIndustry,
                          location: resolvedLocation,
                          dateRange: pickedRange,
                          clearDateRange: pickedRange == null,
                        );
                      },
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpoProvider>();
    final subProvider = context.watch<SubscriptionProvider>();
    final expoRemindersUnlocked = subProvider.hasFeature(
      SubscriptionProvider.featureExpoReminders,
    );
    final expos = provider.filteredExpos;
    final featured = provider.featuredExpos;
    final reminders = provider.activeReminderAlerts;

    return PopScope(
      canPop: !provider.isMapView,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && provider.isMapView) {
          provider.toggleViewMode();
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: provider.isMapView
            ? Center(
                child: AppHeaderIconButton(
                  icon: LucideIcons.arrowLeft,
                  size: 34,
                  iconSize: 17,
                  tooltip: 'Back to Expos List',
                  onTap: provider.toggleViewMode,
                ),
              )
            : null,
        backgroundColor: AppColors.surface,
        toolbarHeight: 66,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Flexible(
                  child: Text(
                    'India Business Expos',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5.5,
                        height: 5.5,
                        decoration: const BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        provider.isSyncingMarket ? 'Syncing' : 'Live',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'Live Indian trade fairs, exhibitions & B2B events',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          // Filter Sheet Trigger
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AppHeaderIconButton(
                  icon: AppIcons.filter,
                  size: 36,
                  iconSize: 16,
                  tooltip: 'Filter Expos',
                  backgroundColor: provider.hasActiveSecondaryFilters
                      ? AppColors.blueTint
                      : AppColors.surfaceVariant,
                  iconColor: provider.hasActiveSecondaryFilters
                      ? AppColors.brandBlue
                      : AppColors.textPrimary,
                  onTap: () => _showAdvancedFilterSheet(provider),
                ),
                if (provider.hasActiveSecondaryFilters)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.brandBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // List / Map View Toggle
          Center(
            child: AppPillButton(
              icon: provider.isMapView ? LucideIcons.list : AppIcons.map,
              label: provider.isMapView ? 'List' : 'Map',
              backgroundColor: provider.isMapView
                  ? AppColors.brandBlue
                  : AppColors.surfaceVariant,
              foregroundColor:
                  provider.isMapView ? Colors.white : AppColors.textPrimary,
              onTap: provider.toggleViewMode,
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.cardShadow,
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: provider.setSearchQuery,
                onSubmitted: (_) => provider.fetchExpos(refresh: true),
                style:
                    const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText:
                      'Search India expos by name, city, state, industry...',
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 17,
                    color: AppColors.textMuted,
                  ),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () {
                            _searchCtrl.clear();
                            provider.setSearchQuery('');
                            provider.fetchExpos(refresh: true);
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                ),
              ),
            ),
          ),

          // Status & Saved Filter Chips
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildStatusChip(provider, 'all', 'All Expos'),
                const SizedBox(width: 7),
                _buildStatusChip(provider, 'ongoing', 'Ongoing'),
                const SizedBox(width: 7),
                _buildStatusChip(provider, 'upcoming', 'Upcoming'),
                const SizedBox(width: 7),
                _buildStatusChip(provider, 'closed', 'Closed'),
                const SizedBox(width: 7),
                _buildStatusChip(
                  provider,
                  'saved',
                  'Saved (${provider.savedCount})',
                ),
                const SizedBox(width: 7),
                _buildStatusChip(provider, 'attended', 'Attended'),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Main Content Area
          Expanded(
            child: provider.isLoading && provider.allLoadedExpos.isEmpty
                ? _buildLoadingSkeletons()
                : provider.errorMessage != null &&
                        provider.allLoadedExpos.isEmpty
                    ? _buildErrorState(provider)
                    : expos.isEmpty
                        ? _buildEmptyState(provider)
                        : provider.isMapView
                            ? ExpoMapView(
                                expos: expos,
                                onOpenDetails: _openDetails,
                              )
                            : RefreshIndicator(
                                onRefresh: () =>
                                    provider.fetchExpos(refresh: true),
                                color: AppColors.brandBlue,
                                child: ListView(
                                  controller: _scrollCtrl,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                  children: [
                                    // Featured Spotlight Carousel (on All tab without search)
                                    if (provider.statusFilter == 'all' &&
                                        provider.searchQuery.trim().isEmpty &&
                                        featured.isNotEmpty) ...[
                                      const Text(
                                        'FEATURED TRADE SHOWS',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.7,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        height: 192,
                                        child: Transform.translate(
                                          offset: const Offset(-16, 0),
                                          child: OverflowBox(
                                            maxWidth: MediaQuery.of(context).size.width,
                                            minWidth: MediaQuery.of(context).size.width,
                                            alignment: Alignment.centerLeft,
                                            child: PageView.builder(
                                              controller: _featuredPageCtrl,
                                              itemCount: featured.length,
                                              onPageChanged: (i) {
                                                setState(() => _featuredPageIndex = i);
                                              },
                                              itemBuilder: (_, idx) => Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 5,
                                                  vertical: 4,
                                                ),
                                                child: _buildFeaturedTile(featured[idx]),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (featured.length > 1) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: List.generate(
                                            featured.length,
                                            (i) {
                                              final isSel = i ==
                                                  _featuredPageIndex.clamp(
                                                    0,
                                                    featured.length - 1,
                                                  );
                                              return AnimatedContainer(
                                                duration: const Duration(milliseconds: 200),
                                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                                width: isSel ? 16 : 6,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  color: isSel
                                                      ? AppColors.textPrimary
                                                      : const Color(0xFFCBD5E1),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 14),
                                      Text(
                                        'ALL EXPOS & TRADE FAIRS (${expos.length})',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.7,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                    ],

                                    ...expos.map(
                                      (expo) => ExpoCard(
                                        expo: expo,
                                        isSaved: provider.isSaved(expo.id),
                                        onTap: () => _openDetails(expo),
                                        onToggleSave: () async {
                                          if (!expoRemindersUnlocked) {
                                            FeatureLockDialog.show(
                                              context,
                                              featureKey: SubscriptionProvider
                                                  .featureExpoReminders,
                                              featureName:
                                                  'Save Expos & Reminders',
                                              description:
                                                  'Save expos, enable event reminders, and add dates to calendar.',
                                            );
                                            return;
                                          }
                                          try {
                                            final saved = await provider
                                                .toggleSave(expo);
                                            if (context.mounted) {
                                              Helpers.showSnackBar(
                                                context,
                                                saved
                                                    ? 'Saved "${expo.name}"'
                                                    : 'Removed from Saved Expos',
                                                isSuccess: saved,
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

                                    if (provider.isLoadingMore)
                                      const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildStatusChip(ExpoProvider provider, String key, String label) {
    return AppFilterChip(
      label: label,
      selected: provider.statusFilter == key,
      onTap: () => provider.setStatusFilter(key),
    );
  }

  Future<DateTimeRange?> _showCompactDateRangeDialog(
    BuildContext context, {
    DateTimeRange? initialRange,
  }) {
    final now = DateTime.now();
    DateTime displayMonth = DateTime(
      (initialRange?.start ?? now).year,
      (initialRange?.start ?? now).month,
      1,
    );
    DateTime? startDate = initialRange != null
        ? DateTime(initialRange.start.year, initialRange.start.month, initialRange.start.day)
        : null;
    DateTime? endDate = initialRange != null
        ? DateTime(initialRange.end.year, initialRange.end.month, initialRange.end.day)
        : null;

    return showDialog<DateTimeRange>(
      context: context,
      barrierColor: const Color(0x660F172A),
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dCtx, setDialogState) {
            final firstWeekdayOffset = displayMonth.weekday % 7; // Sun=0..Sat=6
            final daysInMonth =
                DateTime(displayMonth.year, displayMonth.month + 1, 0).day;
            final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;

            bool isSameDay(DateTime a, DateTime b) =>
                a.year == b.year && a.month == b.month && a.day == b.day;

            void onDayTap(DateTime tapped) {
              setDialogState(() {
                if (startDate == null || (startDate != null && endDate != null)) {
                  startDate = tapped;
                  endDate = null;
                } else if (tapped.isBefore(startDate!)) {
                  endDate = startDate;
                  startDate = tapped;
                } else {
                  endDate = tapped;
                }
              });
            }

            void applyPreset(DateTime s, DateTime e) {
              setDialogState(() {
                startDate = DateTime(s.year, s.month, s.day);
                endDate = DateTime(e.year, e.month, e.day);
                displayMonth = DateTime(s.year, s.month, 1);
              });
            }

            return Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.blueTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.calendar,
                              size: 16,
                              color: AppColors.brandBlue,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Event Date Window',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  startDate == null
                                      ? 'Tap start and end date'
                                      : endDate == null
                                          ? '${DateFormat('dd MMM yyyy').format(startDate!)} — Pick end date'
                                          : '${DateFormat('dd MMM').format(startDate!)} – ${DateFormat('dd MMM yyyy').format(endDate!)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.brandBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () => Navigator.of(dialogCtx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Quick Range Presets
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            AppFilterChip(
                              label: 'This Week',
                              selected: false,
                              onTap: () => applyPreset(
                                now,
                                now.add(const Duration(days: 7)),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppFilterChip(
                              label: 'This Month',
                              selected: false,
                              onTap: () => applyPreset(
                                DateTime(now.year, now.month, 1),
                                DateTime(now.year, now.month + 1, 0),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppFilterChip(
                              label: 'Next 3 Months',
                              selected: false,
                              onTap: () => applyPreset(
                                now,
                                DateTime(now.year, now.month + 3, now.day),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Month Navigation
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(LucideIcons.chevronLeft, size: 18),
                            onPressed: () => setDialogState(() {
                              displayMonth = DateTime(
                                displayMonth.year,
                                displayMonth.month - 1,
                                1,
                              );
                            }),
                          ),
                          Text(
                            DateFormat('MMMM yyyy').format(displayMonth),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(LucideIcons.chevronRight, size: 18),
                            onPressed: () => setDialogState(() {
                              displayMonth = DateTime(
                                displayMonth.year,
                                displayMonth.month + 1,
                                1,
                              );
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Weekday Labels
                      Row(
                        children: const ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                            .map(
                              (d) => Expanded(
                                child: Center(
                                  child: Text(
                                    d,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 6),

                      // Compact Calendar Grid
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: totalCells,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 2,
                          childAspectRatio: 1.15,
                        ),
                        itemBuilder: (_, idx) {
                          final dayNum = idx - firstWeekdayOffset + 1;
                          if (dayNum < 1 || dayNum > daysInMonth) {
                            return const SizedBox.shrink();
                          }
                          final cellDate = DateTime(
                            displayMonth.year,
                            displayMonth.month,
                            dayNum,
                          );
                          final isStart =
                              startDate != null && isSameDay(cellDate, startDate!);
                          final isEnd =
                              endDate != null && isSameDay(cellDate, endDate!);
                          final inBetween = startDate != null &&
                              endDate != null &&
                              cellDate.isAfter(startDate!) &&
                              cellDate.isBefore(endDate!);
                          final isToday = isSameDay(
                            cellDate,
                            DateTime(now.year, now.month, now.day),
                          );

                          return GestureDetector(
                            onTap: () => onDayTap(cellDate),
                            child: Container(
                              decoration: BoxDecoration(
                                color: (isStart || isEnd)
                                    ? AppColors.brandBlue
                                    : inBetween
                                        ? AppColors.blueTint
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: isToday && !isStart && !isEnd
                                    ? Border.all(
                                        color: AppColors.brandBlue,
                                        width: 1,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$dayNum',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: (isStart || isEnd || isToday)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: (isStart || isEnd)
                                      ? Colors.white
                                      : inBetween
                                          ? AppColors.brandBlue
                                          : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),

                      // Bottom Actions
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              text: 'Cancel',
                              variant: AppButtonVariant.secondary,
                              height: 40,
                              onPressed: () => Navigator.of(dialogCtx).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppButton(
                              text: 'Apply',
                              height: 40,
                              onPressed: startDate == null
                                  ? null
                                  : () => Navigator.of(dialogCtx).pop(
                                        DateTimeRange(
                                          start: startDate!,
                                          end: endDate ?? startDate!,
                                        ),
                                      ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReminderAlertBanner(ExpoModel expo) {
    final isLive = expo.liveStatus == ExpoLiveStatus.ongoing;
    return GestureDetector(
      onTap: () => _openDetails(expo),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.amberTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.bell, size: 17, color: AppColors.amber),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isLive
                    ? 'Reminder: "${expo.name}" is Ongoing right now!'
                    : 'Upcoming Reminder: "${expo.name}" (${expo.formattedDateRange})',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 15,
              color: AppColors.amber,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedTile(ExpoModel expo) {
    final bannerUrl = ExpoService.resolveBannerUrl(expo, onWeb: kIsWeb);
    return GestureDetector(
      onTap: () => _openDetails(expo),
      child: Container(
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F0F172A),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bannerUrl.isNotEmpty)
              Image.network(
                bannerUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.45, 1.0],
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xD90F172A),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: _buildFeaturedTileContent(expo),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedTileContent(ExpoModel expo) {
    final statusLabel = expo.liveStatus == ExpoLiveStatus.ongoing
        ? 'Ongoing'
        : expo.liveStatus == ExpoLiveStatus.closed
            ? 'Closed'
            : 'Upcoming';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x990F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Text(
            '$statusLabel • ${expo.formattedDateRange}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFF8FAFC),
            ),
          ),
        ),
        const Spacer(),
        Text(
          expo.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFFF8FAFC),
            height: 1.2,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            const Icon(
              LucideIcons.mapPin,
              size: 12.5,
              color: Color(0xFFE2E8F0),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                expo.locationShort,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFFE2E8F0),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoadingSkeletons() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (_, _) => Container(
        height: 196,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 108,
              decoration: const BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    width: 190,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 11,
                    width: 130,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(6),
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

  Widget _buildEmptyState(ExpoProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.blueTint,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Icon(
                LucideIcons.calendar,
                color: AppColors.brandBlue,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No Matching Business Expos',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Try adjusting your status filter, location, or search keywords.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                _searchCtrl.clear();
                provider.clearAllFilters();
              },
              child: const Text('Clear Filters'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ExpoProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.dangerTint,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Icon(
                LucideIcons.circleAlert,
                color: AppColors.error,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              provider.migrationRequired
                  ? 'Database Migration Required'
                  : 'Connection Issue',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              provider.errorMessage ?? 'Unable to load expos.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => provider.fetchExpos(refresh: true),
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

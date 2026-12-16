import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';

class ExpoProvider with ChangeNotifier {
  static const int _pageSize = 20;

  static const List<String> defaultIndustries = [
    'All Industries',
    'Technology & AI',
    'Manufacturing & Engineering',
    'Industrial Automation',
    'Energy & Electrical',
    'Food & Hospitality',
    'Healthcare & Pharma',
    'Textiles & Apparel',
    'Construction & Real Estate',
    'Finance & Fintech',
    'General Business',
  ];

  // ============================================================================
  // USER DISCOVERY STATE
  // ============================================================================
  final List<ExpoModel> _expos = [];
  final List<({String city, String state})> _locationCatalog = [];
  final Map<String, SavedExpoModel> _savedByExpoId = {};
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  String? _errorMessage;
  bool _migrationRequired = false;

  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all' | 'ongoing' | 'upcoming' | 'closed' | 'saved' | 'attended'
  String _selectedIndustry = 'All Industries';
  String _locationQuery = '';
  DateTimeRange? _dateRange;
  bool _isMapView = false;

  RealtimeChannel? _realtimeChannel;
  Timer? _realtimeDebounce;
  bool _isSyncingMarket = false;
  DateTime? _lastAutoCheckAt;

  bool get isSyncingMarket => _isSyncingMarket;

  List<ExpoModel> get allLoadedExpos => List.unmodifiable(_expos);
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;
  bool get migrationRequired => _migrationRequired;

  String get searchQuery => _searchQuery;
  String get statusFilter => _statusFilter;
  String get selectedIndustry => _selectedIndustry;
  String get locationQuery => _locationQuery;
  DateTimeRange? get dateRange => _dateRange;
  bool get isMapView => _isMapView;

  bool get hasActiveSecondaryFilters =>
      _selectedIndustry != 'All Industries' ||
      _locationQuery.trim().isNotEmpty ||
      _dateRange != null;

  bool isSaved(String expoId) => _savedByExpoId.containsKey(expoId);

  bool isReminderEnabled(String expoId) =>
      _savedByExpoId[expoId]?.reminderEnabled ?? false;

  bool isAttended(String expoId) => _savedByExpoId[expoId]?.attended ?? false;

  int get savedCount => _savedByExpoId.length;

  List<String> get availableIndustries {
    final set = <String>{...defaultIndustries};
    for (final e in _expos) {
      if (e.industry.trim().isNotEmpty) {
        set.add(e.industry.trim());
      }
    }
    return set.toList();
  }

  static const Map<String, String> _stateFullNames = {
    'ap': 'Andhra Pradesh',
    'ar': 'Arunachal Pradesh',
    'as': 'Assam',
    'br': 'Bihar',
    'cg': 'Chhattisgarh',
    'ch': 'Chandigarh',
    'dl': 'Delhi',
    'new delhi': 'Delhi',
    'delhi ncr': 'Delhi',
    'ga': 'Goa',
    'gj': 'Gujarat',
    'hr': 'Haryana',
    'hp': 'Himachal Pradesh',
    'jh': 'Jharkhand',
    'jk': 'Jammu & Kashmir',
    'ka': 'Karnataka',
    'kl': 'Kerala',
    'mh': 'Maharashtra',
    'mp': 'Madhya Pradesh',
    'od': 'Odisha',
    'or': 'Odisha',
    'pb': 'Punjab',
    'rj': 'Rajasthan',
    'tg': 'Telangana',
    'ts': 'Telangana',
    'tn': 'Tamil Nadu',
    'uk': 'Uttarakhand',
    'ut': 'Uttarakhand',
    'up': 'Uttar Pradesh',
    'wb': 'West Bengal',
  };

  static const Map<String, String> _cityToState = {
    'ahmedabad': 'Gujarat',
    'surat': 'Gujarat',
    'vadodara': 'Gujarat',
    'rajkot': 'Gujarat',
    'gandhinagar': 'Gujarat',
    'dahej': 'Gujarat',
    'vapi': 'Gujarat',
    'mumbai': 'Maharashtra',
    'pune': 'Maharashtra',
    'nagpur': 'Maharashtra',
    'nashik': 'Maharashtra',
    'thane': 'Maharashtra',
    'navi mumbai': 'Maharashtra',
    'new delhi': 'Delhi',
    'delhi': 'Delhi',
    'noida': 'Uttar Pradesh',
    'greater noida': 'Uttar Pradesh',
    'lucknow': 'Uttar Pradesh',
    'kanpur': 'Uttar Pradesh',
    'gurugram': 'Haryana',
    'gurgaon': 'Haryana',
    'faridabad': 'Haryana',
    'bengaluru': 'Karnataka',
    'bangalore': 'Karnataka',
    'mysuru': 'Karnataka',
    'chennai': 'Tamil Nadu',
    'coimbatore': 'Tamil Nadu',
    'madurai': 'Tamil Nadu',
    'hyderabad': 'Telangana',
    'kolkata': 'West Bengal',
    'jaipur': 'Rajasthan',
    'udaipur': 'Rajasthan',
    'indore': 'Madhya Pradesh',
    'bhopal': 'Madhya Pradesh',
    'kochi': 'Kerala',
    'thiruvananthapuram': 'Kerala',
    'chandigarh': 'Chandigarh',
    'goa': 'Goa',
    'panaji': 'Goa',
    'visakhapatnam': 'Andhra Pradesh',
    'vijayawada': 'Andhra Pradesh',
    'bhubaneswar': 'Odisha',
    'patna': 'Bihar',
    'ranchi': 'Jharkhand',
    'guwahati': 'Assam',
    'ludhiana': 'Punjab',
    'amritsar': 'Punjab',
    'dehradun': 'Uttarakhand',
  };

  /// Converts short state codes / aliases (e.g. `HR`, `KA`, `TN`, `New Delhi`)
  /// into canonical full state names (`Haryana`, `Karnataka`, `Tamil Nadu`, `Delhi`).
  static String normalizeStateName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return _stateFullNames[trimmed.toLowerCase()] ?? trimmed;
  }

  static String resolveStateFromCityAndRaw(String city, String rawState) {
    final direct = normalizeStateName(rawState);
    if (direct.isNotEmpty) return direct;
    final cityKey = city.trim().toLowerCase();
    if (cityKey.isNotEmpty && _cityToState.containsKey(cityKey)) {
      return _cityToState[cityKey]!;
    }
    return '';
  }

  /// Resolves an expo's canonical full state name, falling back to its city
  /// when `expo.state` is empty in the database.
  static String resolveExpoState(ExpoModel expo) =>
      resolveStateFromCityAndRaw(expo.city, expo.state);

  /// Finds the canonical state for a city from the loaded catalog or city map.
  String resolveStateForCity(String city) {
    final target = city.trim().toLowerCase();
    if (target.isEmpty) return '';
    for (final loc in _locationCatalog) {
      if (loc.city.toLowerCase() == target) {
        final st = resolveStateFromCityAndRaw(loc.city, loc.state);
        if (st.isNotEmpty) return st;
      }
    }
    return resolveStateFromCityAndRaw(city, '');
  }

  /// Returns all DB query variants (full name + short codes) for a state name.
  static List<String> stateQueryVariants(String state) {
    final canonical = normalizeStateName(state);
    if (canonical.isEmpty) return const [];
    final variants = <String>{canonical};
    _stateFullNames.forEach((abbr, full) {
      if (full.toLowerCase() == canonical.toLowerCase()) {
        variants.add(abbr.toUpperCase());
        variants.add(abbr);
      }
    });
    return variants.toList();
  }

  /// Distinct states (full names) across all published expos (even when a filter is active).
  List<String> get availableStates {
    final set = <String>{};
    if (_locationCatalog.isNotEmpty) {
      for (final loc in _locationCatalog) {
        final st = resolveStateFromCityAndRaw(loc.city, loc.state);
        if (st.isNotEmpty) set.add(st);
      }
    } else {
      for (final e in _expos) {
        final st = resolveExpoState(e);
        if (st.isNotEmpty) set.add(st);
      }
    }
    final sorted = set.toList()..sort();
    return ['All States', ...sorted];
  }

  /// Distinct cities across all published expos (optionally scoped to a state).
  List<String> availableCitiesForState(String state) {
    final targetState = normalizeStateName(state).toLowerCase();
    final filterByState = targetState.isNotEmpty && targetState != 'all states';
    final set = <String>{};
    if (_locationCatalog.isNotEmpty) {
      for (final loc in _locationCatalog) {
        if (filterByState &&
            resolveStateFromCityAndRaw(loc.city, loc.state).toLowerCase() !=
                targetState) {
          continue;
        }
        if (loc.city.isNotEmpty) set.add(loc.city);
      }
    } else {
      for (final e in _expos) {
        if (filterByState &&
            resolveExpoState(e).toLowerCase() != targetState) {
          continue;
        }
        final ct = e.city.trim();
        if (ct.isNotEmpty) set.add(ct);
      }
    }
    final sorted = set.toList()..sort();
    return ['All Cities', ...sorted];
  }

  /// Featured ongoing or upcoming expos for the spotlight carousel.
  List<ExpoModel> get featuredExpos {
    return _expos
        .where((e) =>
            e.isFeatured && e.liveStatus != ExpoLiveStatus.closed)
        .toList();
  }

  /// Saved expos with reminders enabled that are Ongoing or starting within 14 days.
  List<ExpoModel> get activeReminderAlerts {
    return _expos.where((e) {
      final saved = _savedByExpoId[e.id];
      if (saved == null || !saved.reminderEnabled) return false;
      final status = e.liveStatus;
      if (status == ExpoLiveStatus.ongoing) return true;
      if (status == ExpoLiveStatus.upcoming) {
        final today = ExpoTimezoneHelper.currentDateInTimezone(e.timezone);
        final diff = e.startDate.difference(today).inDays;
        return diff >= 0 && diff <= 14;
      }
      return false;
    }).toList();
  }

  /// Filtered list matching status, search, industry, location, and date range.
  List<ExpoModel> get filteredExpos {
    final q = _searchQuery.trim().toLowerCase();
    final loc = _locationQuery.trim().toLowerCase();

    final list = _expos.where((expo) {
      final status = expo.liveStatus;

      // 1. Primary Status / Saved / Attended filter
      switch (_statusFilter) {
        case 'ongoing':
          if (status != ExpoLiveStatus.ongoing) return false;
          break;
        case 'upcoming':
          if (status != ExpoLiveStatus.upcoming) return false;
          break;
        case 'closed':
          if (status != ExpoLiveStatus.closed) return false;
          break;
        case 'saved':
          if (!isSaved(expo.id)) return false;
          break;
        case 'attended':
          final saved = _savedByExpoId[expo.id];
          final wasAttended = (saved?.attended ?? false) ||
              (saved != null && status == ExpoLiveStatus.closed);
          if (!wasAttended) return false;
          break;
      }

      // 2. Industry filter
      if (_selectedIndustry != 'All Industries' &&
          expo.industry.toLowerCase() != _selectedIndustry.toLowerCase()) {
        return false;
      }

      // 3. Location filter (matches city, canonical full state name, or short state code)
      if (loc.isNotEmpty) {
        final targetState = normalizeStateName(_locationQuery).toLowerCase();
        final expoState = resolveExpoState(expo).toLowerCase();
        final locMatch = expo.city.toLowerCase().contains(loc) ||
            expo.state.toLowerCase().contains(loc) ||
            (targetState.isNotEmpty && expoState == targetState) ||
            expo.country.toLowerCase().contains(loc) ||
            expo.venueName.toLowerCase().contains(loc);
        if (!locMatch) return false;
      }

      // 4. Date range overlap filter
      if (_dateRange != null) {
        final from = DateTime.utc(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final to = DateTime.utc(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
        );
        if (expo.endDate.isBefore(from) || expo.startDate.isAfter(to)) {
          return false;
        }
      }

      // 5. Search query
      if (q.isNotEmpty) {
        final matched = expo.name.toLowerCase().contains(q) ||
            expo.city.toLowerCase().contains(q) ||
            expo.country.toLowerCase().contains(q) ||
            expo.industry.toLowerCase().contains(q) ||
            expo.organiserName.toLowerCase().contains(q) ||
            expo.venueName.toLowerCase().contains(q);
        if (!matched) return false;
      }

      return true;
    }).toList();

    // Sort: Ongoing first, then Upcoming (soonest first), then Closed (most recent first)
    list.sort((a, b) {
      int rank(ExpoLiveStatus s) {
        switch (s) {
          case ExpoLiveStatus.ongoing:
            return 0;
          case ExpoLiveStatus.upcoming:
            return 1;
          case ExpoLiveStatus.closed:
            return 2;
        }
      }

      final rA = rank(a.liveStatus);
      final rB = rank(b.liveStatus);
      if (rA != rB) return rA.compareTo(rB);
      if (a.liveStatus == ExpoLiveStatus.closed) {
        return b.endDate.compareTo(a.endDate);
      }
      return a.startDate.compareTo(b.startDate);
    });

    return list;
  }

  Future<void> fetchExpos({bool refresh = true}) async {
    if (refresh) {
      _page = 1;
      _hasMore = true;
      _isLoading = true;
      _errorMessage = null;
      _migrationRequired = false;
      notifyListeners();
    }

    try {
      final hasSecondaryOrSearch = _searchQuery.trim().isNotEmpty ||
          _selectedIndustry != 'All Industries' ||
          _locationQuery.trim().isNotEmpty ||
          _dateRange != null;

      final results = await Future.wait([
        ExpoService.fetchExpos(
          page: _page,
          pageSize: _pageSize,
          search: _searchQuery,
          industry: _selectedIndustry,
          country: _locationQuery,
          fromDate: _dateRange?.start,
          toDate: _dateRange?.end,
        ),
        ExpoService.fetchMySavedExpos(),
        if (refresh && hasSecondaryOrSearch) ExpoService.fetchStateCityCatalog(),
      ]);

      final fetchedExpos = results[0] as List<ExpoModel>;
      final savedList = results[1] as List<SavedExpoModel>;
      if (refresh && hasSecondaryOrSearch && results.length > 2) {
        _locationCatalog
          ..clear()
          ..addAll(results[2] as List<({String city, String state})>);
      } else if (refresh && !hasSecondaryOrSearch) {
        _locationCatalog
          ..clear()
          ..addAll(
            fetchedExpos.map((e) => (city: e.city.trim(), state: e.state.trim())),
          );
      }

      String dedupeKey(ExpoModel e) {
        final normName = e.name
            .replaceAll(RegExp(r'[–—-]+'), '-')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
            .toLowerCase();
        final dateStr = e.startDate.toIso8601String().split('T').first;
        final normCity = e.city.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
        return '$normName::$dateStr::$normCity';
      }

      if (refresh) {
        final seenKeys = <String>{};
        _expos.clear();
        for (final item in fetchedExpos) {
          final k = dedupeKey(item);
          if (seenKeys.add(k)) {
            _expos.add(item);
          }
        }
      } else {
        final existingIds = _expos.map((e) => e.id).toSet();
        final existingKeys = _expos.map(dedupeKey).toSet();
        for (final item in fetchedExpos) {
          final k = dedupeKey(item);
          if (!existingIds.contains(item.id) && existingKeys.add(k)) {
            _expos.add(item);
          }
        }
      }

      _savedByExpoId
        ..clear()
        ..addEntries(savedList.map((s) => MapEntry(s.expoId, s)));

      _hasMore = fetchedExpos.length >= _pageSize;
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('PGRST205') ||
          raw.contains('42P01') ||
          (raw.contains('expos') && raw.contains('does not exist'))) {
        _migrationRequired = true;
        _errorMessage =
            'Database table "public.expos" is not set up yet. Run supabase/migrations/012_business_expos.sql in your Supabase SQL Editor.';
      } else {
        _errorMessage = 'Unable to load business expos. Please check your connection and retry.';
      }
      debugPrint('[ExpoProvider.fetchExpos Error]: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final nextPage = _page + 1;
      final more = await ExpoService.fetchExpos(
        page: nextPage,
        pageSize: _pageSize,
        search: _searchQuery,
        industry: _selectedIndustry,
        country: _locationQuery,
        fromDate: _dateRange?.start,
        toDate: _dateRange?.end,
      );
      final existingIds = _expos.map((e) => e.id).toSet();
      for (final item in more) {
        if (!existingIds.contains(item.id)) {
          _expos.add(item);
        }
      }
      _page = nextPage;
      _hasMore = more.length >= _pageSize;
    } catch (e) {
      debugPrint('[ExpoProvider.loadMore Error]: $e');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(String filter) {
    if (_statusFilter != filter) {
      _statusFilter = filter;
      notifyListeners();
    }
  }

  void applySecondaryFilters({
    String? industry,
    String? location,
    DateTimeRange? dateRange,
    bool clearDateRange = false,
  }) {
    if (industry != null) _selectedIndustry = industry;
    if (location != null) _locationQuery = location;
    if (clearDateRange) {
      _dateRange = null;
    } else if (dateRange != null) {
      _dateRange = dateRange;
    }
    fetchExpos(refresh: true);
  }

  void clearAllFilters() {
    _searchQuery = '';
    _statusFilter = 'all';
    _selectedIndustry = 'All Industries';
    _locationQuery = '';
    _dateRange = null;
    fetchExpos(refresh: true);
  }

  void toggleViewMode() {
    _isMapView = !_isMapView;
    notifyListeners();
  }

  Future<bool> toggleSave(ExpoModel expo) async {
    final currentlySaved = isSaved(expo.id);
    if (currentlySaved) {
      final prev = _savedByExpoId.remove(expo.id);
      notifyListeners();
      try {
        await ExpoService.unsaveExpo(expo.id);
        return false;
      } catch (e) {
        if (prev != null) _savedByExpoId[expo.id] = prev;
        notifyListeners();
        rethrow;
      }
    } else {
      final saved = await ExpoService.saveExpo(expoId: expo.id);
      _savedByExpoId[expo.id] = saved;
      notifyListeners();
      return true;
    }
  }

  Future<bool> toggleReminder(ExpoModel expo) async {
    final existing = _savedByExpoId[expo.id];
    final nextReminder = !(existing?.reminderEnabled ?? false);
    final updated = await ExpoService.saveExpo(
      expoId: expo.id,
      reminderEnabled: nextReminder,
      attended: existing?.attended ?? false,
    );
    _savedByExpoId[expo.id] = updated;
    notifyListeners();
    return nextReminder;
  }

  Future<bool> toggleAttended(ExpoModel expo) async {
    final existing = _savedByExpoId[expo.id];
    final nextAttended = !(existing?.attended ?? false);
    final updated = await ExpoService.saveExpo(
      expoId: expo.id,
      reminderEnabled: existing?.reminderEnabled ?? false,
      attended: nextAttended,
    );
    _savedByExpoId[expo.id] = updated;
    notifyListeners();
    return nextAttended;
  }

  // ============================================================================
  // ADMIN PANEL EXPO MANAGEMENT STATE
  // ============================================================================
  final List<ExpoModel> _adminExpos = [];
  AdminExpoStats _adminStats = const AdminExpoStats();
  bool _isLoadingAdmin = false;
  bool _isMutatingAdmin = false;
  String? _adminError;

  List<ExpoModel> get adminExpos => List.unmodifiable(_adminExpos);
  AdminExpoStats get adminStats => _adminStats;
  bool get isLoadingAdmin => _isLoadingAdmin;
  bool get isMutatingAdmin => _isMutatingAdmin;
  String? get adminError => _adminError;

  Future<void> fetchAdminExpos({String search = ''}) async {
    _isLoadingAdmin = true;
    _adminError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        ExpoService.fetchExpos(
          page: 1,
          pageSize: 100,
          search: search,
          includeUnpublished: true,
        ),
        ExpoService.fetchAdminExpoStats(),
      ]);

      _adminExpos
        ..clear()
        ..addAll(results[0] as List<ExpoModel>);
      _adminStats = results[1] as AdminExpoStats;
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('PGRST205') ||
          raw.contains('42P01') ||
          (raw.contains('expos') && raw.contains('does not exist'))) {
        _adminError =
            'Run supabase/migrations/012_business_expos.sql in Supabase SQL Editor to enable Expo Management.';
      } else {
        _adminError = raw.replaceFirst('Exception: ', '');
      }
      debugPrint('[ExpoProvider.fetchAdminExpos Error]: $e');
    } finally {
      _isLoadingAdmin = false;
      notifyListeners();
    }
  }

  Future<void> adminCreateExpo(ExpoModel draft) async {
    _isMutatingAdmin = true;
    notifyListeners();
    try {
      final created = await ExpoService.createExpo(draft);
      _adminExpos.insert(0, created);
      if (created.isPublished) {
        _expos.insert(0, created);
      }
      await fetchAdminExpos();
    } finally {
      _isMutatingAdmin = false;
      notifyListeners();
    }
  }

  Future<void> adminUpdateExpo(String id, ExpoModel draft) async {
    _isMutatingAdmin = true;
    notifyListeners();
    try {
      final updated = await ExpoService.updateExpo(id, draft);
      final aIdx = _adminExpos.indexWhere((e) => e.id == id);
      if (aIdx != -1) _adminExpos[aIdx] = updated;
      final uIdx = _expos.indexWhere((e) => e.id == id);
      if (updated.isPublished) {
        if (uIdx != -1) {
          _expos[uIdx] = updated;
        } else {
          _expos.add(updated);
        }
      } else if (uIdx != -1) {
        _expos.removeAt(uIdx);
      }
      await fetchAdminExpos();
    } finally {
      _isMutatingAdmin = false;
      notifyListeners();
    }
  }

  Future<void> adminTogglePublished(ExpoModel expo) async {
    await ExpoService.setExpoPublished(expo.id, !expo.isPublished);
    await fetchAdminExpos();
    await fetchExpos(refresh: true);
  }

  Future<void> adminMarkVerified(ExpoModel expo) async {
    await ExpoService.markExpoVerified(expo.id);
    await fetchAdminExpos();
    await fetchExpos(refresh: true);
  }

  /// Connects Supabase Realtime + checks live market expos if needed.
  Future<void> initAutoLiveSync() async {
    _ensureRealtimeSubscribed();
    await fetchExpos(refresh: true);
    unawaited(checkAndSyncLiveMarketExpos());
  }

  void _ensureRealtimeSubscribed() {
    if (_realtimeChannel != null) return;
    try {
      _realtimeChannel = ExpoService.subscribeToExpoUpdates(() {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 600), () {
          fetchExpos(refresh: true);
        });
      });
    } catch (e) {
      debugPrint('[ExpoProvider Realtime Init Warning]: $e');
    }
  }

  /// Checks official Indian expo calendars via `sync-expos` Edge Function.
  /// Returns the number of synced events (>0 if new/updated events were fetched).
  Future<int> checkAndSyncLiveMarketExpos({bool force = false}) async {
    if (_isSyncingMarket) return 0;
    if (!force &&
        _lastAutoCheckAt != null &&
        DateTime.now().difference(_lastAutoCheckAt!).inMinutes < 15) {
      return 0;
    }

    _isSyncingMarket = true;
    notifyListeners();
    try {
      _lastAutoCheckAt = DateTime.now();
      final res = await ExpoService.autoSyncLiveIndiaExpos(force: force);
      final synced = (res['synced'] as num?)?.toInt() ?? 0;
      if (synced > 0) {
        await fetchExpos(refresh: true);
      }
      return synced;
    } catch (e) {
      debugPrint('[ExpoProvider AutoSync Soft Failure]: $e');
      if (force) rethrow;
      return 0;
    } finally {
      _isSyncingMarket = false;
      notifyListeners();
    }
  }

  Future<int> adminAutoSyncLiveExpos() async {
    final count = await checkAndSyncLiveMarketExpos(force: true);
    await fetchAdminExpos();
    return count;
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    final ch = _realtimeChannel;
    if (ch != null) {
      ExpoService.unsubscribeExpoUpdates(ch);
      _realtimeChannel = null;
    }
    super.dispose();
  }

  Future<void> adminDeleteExpo(String id) async {
    await ExpoService.deleteExpo(id);
    _adminExpos.removeWhere((e) => e.id == id);
    _expos.removeWhere((e) => e.id == id);
    _savedByExpoId.remove(id);
    await fetchAdminExpos();
  }
}

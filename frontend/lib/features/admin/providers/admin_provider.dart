import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/admin/models/admin_models.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';

class AdminProvider with ChangeNotifier {
  SupabaseClient get _supabase => SupabaseConfig.client;

  // ============================================================================
  // DASHBOARD STATE
  // ============================================================================
  AdminDashboardStats _dashboardStats = AdminDashboardStats();
  bool _isLoadingDashboard = false;
  String? _dashboardError;

  AdminDashboardStats get dashboardStats => _dashboardStats;
  bool get isLoadingDashboard => _isLoadingDashboard;
  String? get dashboardError => _dashboardError;

  // ============================================================================
  // USER MANAGEMENT STATE
  // ============================================================================
  List<AdminUserSummary> _users = [];
  List<AdminUserSummary> _allUsersDropdown = [];
  bool _isLoadingUsers = false;
  bool _isMutatingUser = false;
  bool _lastCreateEmailSent = false;
  String? _lastCreateEmailError;
  String? _usersError;
  int _totalUsersCount = 0;
  int _userPage = 1;
  static const int _userPageSize = 20;

  String _userSearch = '';
  String _userStatusFilter = 'all'; // 'all', 'active', 'inactive'
  AdminDateRangePreset _userDatePreset = AdminDateRangePreset.all;
  DateTimeRange? _userCustomDateRange;

  List<AdminUserSummary> get users => _users;
  List<AdminUserSummary> get allUsersDropdown => _allUsersDropdown;
  bool get isLoadingUsers => _isLoadingUsers;
  bool get isMutatingUser => _isMutatingUser;
  bool get lastCreateEmailSent => _lastCreateEmailSent;
  String? get lastCreateEmailError => _lastCreateEmailError;
  String? get usersError => _usersError;
  int get totalUsersCount => _totalUsersCount;
  int get userPage => _userPage;
  int get totalUserPages => (_totalUsersCount / _userPageSize).ceil().clamp(1, 9999);
  bool get hasMoreUsers => _users.length < _totalUsersCount;

  String get userSearch => _userSearch;
  String get userStatusFilter => _userStatusFilter;
  AdminDateRangePreset get userDatePreset => _userDatePreset;
  DateTimeRange? get userCustomDateRange => _userCustomDateRange;

  // ============================================================================
  // SCANNED BUSINESS CARDS STATE (GLOBAL & USER-WISE)
  // ============================================================================
  List<AdminScannedCardItem> _cards = [];
  bool _isLoadingCards = false;
  String? _cardsError;
  int _totalCardsCount = 0;
  int _cardPage = 1;
  int _cardsRequestId = 0;
  static const int _cardPageSize = 20;

  String _cardSearch = '';
  String? _selectedUserId; // null = All Users
  String _cardStatusFilter = 'all'; // 'all', 'completed', 'processing', 'failed'
  AdminDateRangePreset _cardDatePreset = AdminDateRangePreset.all;
  DateTimeRange? _cardCustomDateRange;
  bool _sortDescending = true;

  List<AdminScannedCardItem> get cards => _cards;
  bool get isLoadingCards => _isLoadingCards;
  String? get cardsError => _cardsError;
  int get totalCardsCount => _totalCardsCount;
  int get cardPage => _cardPage;
  int get totalCardPages => (_totalCardsCount / _cardPageSize).ceil().clamp(1, 9999);
  bool get hasMoreCards => _cards.length < _totalCardsCount;

  String get cardSearch => _cardSearch;
  String? get selectedUserId => _selectedUserId;
  String get cardStatusFilter => _cardStatusFilter;
  AdminDateRangePreset get cardDatePreset => _cardDatePreset;
  DateTimeRange? get cardCustomDateRange => _cardCustomDateRange;
  bool get sortDescending => _sortDescending;

  // ============================================================================
  // DATE RANGE HELPER
  // ============================================================================
  static DateTimeRange? resolveDateRange(
    AdminDateRangePreset preset,
    DateTimeRange? customRange,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    switch (preset) {
      case AdminDateRangePreset.all:
        return null;
      case AdminDateRangePreset.today:
        return DateTimeRange(start: todayStart, end: todayEnd);
      case AdminDateRangePreset.yesterday:
        final yStart = todayStart.subtract(const Duration(days: 1));
        final yEnd = DateTime(yStart.year, yStart.month, yStart.day, 23, 59, 59, 999);
        return DateTimeRange(start: yStart, end: yEnd);
      case AdminDateRangePreset.last7Days:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 6)),
          end: todayEnd,
        );
      case AdminDateRangePreset.last30Days:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 29)),
          end: todayEnd,
        );
      case AdminDateRangePreset.thisMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: todayEnd,
        );
      case AdminDateRangePreset.custom:
        if (customRange == null) return null;
        return DateTimeRange(
          start: DateTime(
            customRange.start.year,
            customRange.start.month,
            customRange.start.day,
          ),
          end: DateTime(
            customRange.end.year,
            customRange.end.month,
            customRange.end.day,
            23,
            59,
            59,
            999,
          ),
        );
    }
  }

  // ============================================================================
  // 1. ADMIN DASHBOARD
  // ============================================================================
  Future<void> fetchDashboardStats() async {
    _isLoadingDashboard = true;
    _dashboardError = null;
    notifyListeners();

    try {
      final data = await _supabase.rpc('get_admin_dashboard_stats');
      if (data is Map<String, dynamic>) {
        _dashboardStats = AdminDashboardStats.fromJson(data);
      }
    } catch (e) {
      debugPrint('[Admin Dashboard Error]: $e');
      _dashboardError = 'Failed to load admin dashboard statistics.';
    } finally {
      _isLoadingDashboard = false;
      notifyListeners();
    }
  }

  // ============================================================================
  // 2. USER MANAGEMENT (PAGINATED & FILTERED VIA POSTGRES RPC)
  // ============================================================================
  Future<void> fetchUsers({bool refresh = false, bool loadMore = false}) async {
    if (refresh) {
      _userPage = 1;
    } else if (loadMore) {
      if (!hasMoreUsers || _isLoadingUsers) return;
      _userPage += 1;
    }

    _isLoadingUsers = true;
    _usersError = null;
    notifyListeners();

    try {
      final range = resolveDateRange(_userDatePreset, _userCustomDateRange);
      final int offset = (_userPage - 1) * _userPageSize;

      final res = await _supabase.rpc('get_admin_users_summary', params: {
        'p_search': _userSearch.trim(),
        'p_status': _userStatusFilter,
        'p_date_from': range?.start.toUtc().toIso8601String(),
        'p_date_to': range?.end.toUtc().toIso8601String(),
        'p_limit': _userPageSize,
        'p_offset': offset,
      });

      if (res is Map<String, dynamic>) {
        _totalUsersCount = (res['total'] ?? 0) as int;
        final List rawList = res['users'] as List? ?? [];
        final fetched = rawList
            .map((e) => AdminUserSummary.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        if (refresh || _userPage == 1) {
          _users = fetched;
        } else {
          _users.addAll(fetched);
        }
      }
    } catch (e) {
      debugPrint('[Admin Fetch Users Error]: $e');
      _usersError = 'Failed to load registered users.';
    } finally {
      _isLoadingUsers = false;
      notifyListeners();
    }
  }

  Future<void> fetchAllUsersDropdown() async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select('id, name, email, role, is_active')
          .order('name', ascending: true);

      _allUsersDropdown = (rows as List)
          .map((e) => AdminUserSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (e) {
      debugPrint('[Admin Users Dropdown Error]: $e');
    }
  }

  void setUserSearch(String query) {
    _userSearch = query;
    fetchUsers(refresh: true);
  }

  void setUserStatusFilter(String status) {
    _userStatusFilter = status;
    fetchUsers(refresh: true);
  }

  void setUserDateFilter(AdminDateRangePreset preset, {DateTimeRange? customRange}) {
    _userDatePreset = preset;
    if (preset == AdminDateRangePreset.custom) {
      _userCustomDateRange = customRange;
    } else {
      _userCustomDateRange = null;
    }
    fetchUsers(refresh: true);
  }

  void resetUserFilters() {
    _userSearch = '';
    _userStatusFilter = 'all';
    _userDatePreset = AdminDateRangePreset.all;
    _userCustomDateRange = null;
    fetchUsers(refresh: true);
  }

  /// Create a new User via `admin-users` Edge Function, with automatic direct Supabase fallback
  Future<String?> createUser({
    required String name,
    required String email,
    required String mobile,
    required String password,
    String geminiApiKey = '',
  }) async {
    _isMutatingUser = true;
    _lastCreateEmailSent = false;
    _lastCreateEmailError = null;
    notifyListeners();

    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanMobile = mobile.trim();

    try {
      // Primary: Try `admin-users` Edge Function
      try {
        final session = _supabase.auth.currentSession;
        final res = await _supabase.functions.invoke(
          'admin-users',
          headers: session != null
              ? {'Authorization': 'Bearer ${session.accessToken}'}
              : null,
          body: {
            'action': 'create_user',
            'name': cleanName,
            'email': cleanEmail,
            'mobile': cleanMobile,
            'password': password,
            'geminiApiKey': geminiApiKey.trim(),
          },
        );

        final data = res.data;
        if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
          _lastCreateEmailSent = data['emailSent'] == true;
          _lastCreateEmailError = data['emailError']?.toString();
          await Future.wait([
            fetchUsers(refresh: true),
            fetchAllUsersDropdown(),
            fetchDashboardStats(),
          ]);
          return null;
        }
        if (data is Map && data['message'] != null) {
          return data['message'].toString();
        }
      } on FunctionException catch (fnErr) {
        if (fnErr.status != 404) {
          final details = fnErr.details;
          final msg = (details is Map && details['message'] != null)
              ? details['message'].toString()
              : (fnErr.reasonPhrase ?? 'Edge Function error (${fnErr.status})');
          return msg;
        }
        _lastCreateEmailSent = false;
        _lastCreateEmailError = 'Edge Function not deployed';
      } catch (edgeErr) {
        _lastCreateEmailSent = false;
        _lastCreateEmailError = 'Edge Function unavailable';
        debugPrint('[admin-users Edge Function unavailable, using direct fallback]: $edgeErr');
      }

      // Fallback: Create user via isolated GoTrueClient (does not affect Admin session)
      final tempAuth = GoTrueClient(
        url: '${SupabaseConfig.supabaseUrl}/auth/v1',
        headers: {
          'apikey': SupabaseConfig.supabaseAnonKey,
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        autoRefreshToken: false,
        flowType: AuthFlowType.implicit,
      );

      try {
        final signUpRes = await tempAuth.signUp(
          email: cleanEmail,
          password: password,
          data: {
            'name': cleanName,
            'mobile': cleanMobile,
          },
        );

        final createdUser = signUpRes.user;
        if (createdUser == null) {
          return 'Could not create user account.';
        }

        // Auto-confirm email & ensure profile via Admin RPC/RLS
        try {
          await _supabase.rpc('admin_confirm_user_email', params: {
            'p_user_id': createdUser.id,
          });
        } catch (_) {}

        try {
          await _supabase.from('profiles').upsert({
            'id': createdUser.id,
            'name': cleanName,
            'email': cleanEmail,
            'mobile': cleanMobile,
            'role': 'user',
            'is_active': true,
          });
        } catch (_) {}

        await Future.wait([
          fetchUsers(refresh: true),
          fetchAllUsersDropdown(),
          fetchDashboardStats(),
        ]);
        return null;
      } on AuthException catch (e) {
        return e.message;
      } finally {
        tempAuth.dispose();
      }
    } catch (e) {
      return 'Error creating user: $e';
    } finally {
      _isMutatingUser = false;
      notifyListeners();
    }
  }

  /// Update a User's profile via `admin-users` Edge Function, with direct Admin RLS fallback
  Future<String?> updateUser({
    required String userId,
    required String name,
    required String mobile,
    String? geminiApiKey,
    bool? isActive,
  }) async {
    _isMutatingUser = true;
    _lastCreateEmailSent = false;
    _lastCreateEmailError = null;
    notifyListeners();

    final cleanName = name.trim();
    final cleanMobile = mobile.trim();

    try {
      try {
        final res = await _supabase.functions.invoke(
          'admin-users',
          body: {
            'action': 'update_user',
            'userId': userId,
            'name': cleanName,
            'mobile': cleanMobile,
            if (geminiApiKey != null) 'geminiApiKey': geminiApiKey.trim(),
            if (isActive != null) 'isActive': isActive,
          },
        );

        final data = res.data;
        if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
          final idx = _users.indexWhere((u) => u.id == userId);
          if (idx != -1) {
            _users[idx] = _users[idx].copyWith(
              name: cleanName,
              mobile: cleanMobile,
              geminiApiKey: geminiApiKey?.trim(),
              isActive: isActive,
            );
          }
          await fetchDashboardStats();
          return null;
        }
      } catch (edgeErr) {
        debugPrint('[update_user Edge Function fallback]: $edgeErr');
      }

      // Fallback: Direct update protected by Admin RLS
      final updatePayload = <String, dynamic>{
        'name': cleanName,
        'mobile': cleanMobile,
        if (geminiApiKey != null) 'gemini_api_key': geminiApiKey.trim(),
        if (isActive != null) 'is_active': isActive,
      };
      await _supabase.from('profiles').update(updatePayload).eq('id', userId);

      final idx = _users.indexWhere((u) => u.id == userId);
      if (idx != -1) {
        _users[idx] = _users[idx].copyWith(
          name: cleanName,
          mobile: cleanMobile,
          geminiApiKey: geminiApiKey?.trim(),
          isActive: isActive,
        );
      }
      await fetchDashboardStats();
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (e) {
      return 'Error updating user: $e';
    } finally {
      _isMutatingUser = false;
      notifyListeners();
    }
  }

  /// Activate or Deactivate a user via `admin-users` Edge Function, with direct Admin RLS fallback
  Future<String?> toggleUserStatus({
    required String userId,
    required bool isActive,
  }) async {
    _isMutatingUser = true;
    _lastCreateEmailSent = false;
    _lastCreateEmailError = null;
    notifyListeners();

    try {
      try {
        final res = await _supabase.functions.invoke(
          'admin-users',
          body: {
            'action': 'toggle_status',
            'userId': userId,
            'isActive': isActive,
          },
        );

        final data = res.data;
        if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
          final idx = _users.indexWhere((u) => u.id == userId);
          if (idx != -1) {
            _users[idx] = _users[idx].copyWith(isActive: isActive);
          }
          await fetchDashboardStats();
          return null;
        }
      } catch (edgeErr) {
        debugPrint('[toggle_status Edge Function fallback]: $edgeErr');
      }

      // Fallback: Direct update protected by Admin RLS
      if (_supabase.auth.currentUser?.id == userId && !isActive) {
        return 'You cannot deactivate your own admin account.';
      }
      await _supabase
          .from('profiles')
          .update({'is_active': isActive})
          .eq('id', userId);

      final idx = _users.indexWhere((u) => u.id == userId);
      if (idx != -1) {
        _users[idx] = _users[idx].copyWith(isActive: isActive);
      }
      await fetchDashboardStats();
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (e) {
      return 'Error changing status: $e';
    } finally {
      _isMutatingUser = false;
      notifyListeners();
    }
  }

  // ============================================================================
  // 3. SCANNED BUSINESS CARDS (SERVER-SIDE FILTERING & PAGINATION)
  // ============================================================================
  Future<void> fetchScannedCards({
    bool refresh = false,
    bool loadMore = false,
    String? overrideUserId,
  }) async {
    if (overrideUserId != null) {
      _selectedUserId = overrideUserId.isEmpty ? null : overrideUserId;
    }

    if (refresh) {
      _cardPage = 1;
      if (overrideUserId != null) {
        _cards = [];
        _totalCardsCount = 0;
      }
    } else if (loadMore) {
      if (!hasMoreCards || _isLoadingCards) return;
      _cardPage += 1;
    }

    final int requestId = ++_cardsRequestId;
    _isLoadingCards = true;
    _cardsError = null;
    notifyListeners();

    try {
      final int from = (_cardPage - 1) * _cardPageSize;
      final int to = from + _cardPageSize - 1;
      final range = resolveDateRange(_cardDatePreset, _cardCustomDateRange);
      final q = _cardSearch.trim();

      var query = _supabase.from('business_cards').select('*');

      if (_selectedUserId != null && _selectedUserId!.isNotEmpty) {
        query = query.eq('user_id', _selectedUserId!);
      }

      if (_cardStatusFilter != 'all') {
        query = query.eq('processing_status', _cardStatusFilter);
      }

      if (range != null) {
        query = query
            .gte('created_at', range.start.toUtc().toIso8601String())
            .lte('created_at', range.end.toUtc().toIso8601String());
      }

      // Server-side search across person_name, company_name, phone, email, owner name/email, and extracted_text
      if (q.isNotEmpty) {
        final safeQ = q.replaceAll(',', ' ');
        final searchFutures = await Future.wait<dynamic>([
          _supabase
              .from('contacts')
              .select('business_card_id')
              .not('business_card_id', 'is', null)
              .or(
                'person_name.ilike.%$safeQ%,company_name.ilike.%$safeQ%,phone.ilike.%$safeQ%,email.ilike.%$safeQ%',
              ),
          _supabase
              .from('profiles')
              .select('id')
              .or('name.ilike.%$safeQ%,email.ilike.%$safeQ%'),
        ]);

        final matchedCardIds = (searchFutures[0] as List)
            .map((r) => r['business_card_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();

        final matchedUserIds = (searchFutures[1] as List)
            .map((r) => r['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();

        final orClauses = <String>['extracted_text.ilike.%$safeQ%'];
        if (matchedCardIds.isNotEmpty) {
          orClauses.add('id.in.(${matchedCardIds.join(',')})');
        }
        if (matchedUserIds.isNotEmpty) {
          orClauses.add('user_id.in.(${matchedUserIds.join(',')})');
        }

        query = query.or(orClauses.join(','));
      }

      final response = await query
          .order('created_at', ascending: !_sortDescending)
          .range(from, to)
          .count(CountOption.exact);

      if (requestId != _cardsRequestId) return;

      final List cardRows = response.data;
      _totalCardsCount = response.count;

      if (cardRows.isEmpty) {
        if (refresh || _cardPage == 1) {
          _cards = [];
        }
        return;
      }

      // Fetch linked contacts & owner profiles for this page only
      final cardIds = cardRows.map((c) => c['id'].toString()).toList();
      final userIds = cardRows.map((c) => c['user_id'].toString()).toSet().toList();

      final joinResults = await Future.wait<dynamic>([
        _supabase
            .from('contacts')
            .select()
            .inFilter('business_card_id', cardIds),
        _supabase
            .from('profiles')
            .select('id, name, email')
            .inFilter('id', userIds),
      ]);

      if (requestId != _cardsRequestId) return;

      final Map<String, ContactModel> contactByCardId = {};
      for (final row in (joinResults[0] as List)) {
        final map = Map<String, dynamic>.from(row);
        final cid = map['business_card_id']?.toString();
        if (cid != null && cid.isNotEmpty && !contactByCardId.containsKey(cid)) {
          contactByCardId[cid] = ContactModel.fromJson(map);
        }
      }

      final Map<String, Map<String, dynamic>> profileById = {};
      for (final row in (joinResults[1] as List)) {
        final map = Map<String, dynamic>.from(row);
        profileById[map['id'].toString()] = map;
      }

      final fetchedItems = cardRows.map((raw) {
        final map = Map<String, dynamic>.from(raw);
        final cardId = map['id'].toString();
        final userId = map['user_id'].toString();
        final owner = profileById[userId];
        final created = map['created_at'] != null
            ? DateTime.tryParse(map['created_at'].toString())
            : null;

        return AdminScannedCardItem(
          cardId: cardId,
          userId: userId,
          ownerName: (owner?['name'] ?? '').toString(),
          ownerEmail: (owner?['email'] ?? '').toString(),
          originalImage: (map['original_image'] ?? '').toString(),
          backImage: (map['back_image'] ?? '').toString(),
          extractedText: (map['extracted_text'] ?? '').toString(),
          processingStatus: (map['processing_status'] ?? 'completed').toString(),
          createdAt: created,
          contact: contactByCardId[cardId],
        );
      }).toList();

      if (refresh || _cardPage == 1) {
        _cards = fetchedItems;
      } else {
        _cards.addAll(fetchedItems);
      }
    } catch (e) {
      if (requestId != _cardsRequestId) return;
      debugPrint('[Admin Fetch Cards Error]: $e');
      _cardsError = 'Failed to load scanned business cards.';
    } finally {
      if (requestId == _cardsRequestId) {
        _isLoadingCards = false;
        notifyListeners();
      }
    }
  }

  void setCardSearch(String query) {
    _cardSearch = query;
    fetchScannedCards(refresh: true);
  }

  void setCardUserFilter(String? userId) {
    _selectedUserId = (userId != null && userId.isEmpty) ? null : userId;
    fetchScannedCards(refresh: true);
  }

  void setCardStatusFilter(String status) {
    _cardStatusFilter = status;
    fetchScannedCards(refresh: true);
  }

  void setCardDateFilter(AdminDateRangePreset preset, {DateTimeRange? customRange}) {
    _cardDatePreset = preset;
    if (preset == AdminDateRangePreset.custom) {
      _cardCustomDateRange = customRange;
    } else {
      _cardCustomDateRange = null;
    }
    fetchScannedCards(refresh: true);
  }

  void toggleCardSortOrder() {
    _sortDescending = !_sortDescending;
    fetchScannedCards(refresh: true);
  }

  void resetCardFilters({bool keepSelectedUser = false, bool fetch = true}) {
    _cardSearch = '';
    if (!keepSelectedUser) _selectedUserId = null;
    _cardStatusFilter = 'all';
    _cardDatePreset = AdminDateRangePreset.all;
    _cardCustomDateRange = null;
    _sortDescending = true;
    if (fetch) {
      fetchScannedCards(refresh: true);
    }
  }

  /// Resend login credentials (sets a new temporary password & emails the user)
  Future<String?> resendUserCredentials({
    required String userId,
    required String password,
  }) async {
    _isMutatingUser = true;
    _lastCreateEmailSent = false;
    _lastCreateEmailError = null;
    notifyListeners();

    try {
      final session = _supabase.auth.currentSession;
      final res = await _supabase.functions.invoke(
        'admin-users',
        headers: session != null
            ? {'Authorization': 'Bearer ${session.accessToken}'}
            : null,
        body: {
          'action': 'resend_credentials',
          'userId': userId,
          'password': password,
        },
      );

      final data = res.data;
      if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
        _lastCreateEmailSent = data['emailSent'] == true;
        _lastCreateEmailError = data['emailError']?.toString();
        if (!_lastCreateEmailSent) {
          return _lastCreateEmailError ?? 'Failed to send email.';
        }
        return null;
      }
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      return 'Failed to resend login credentials.';
    } on FunctionException catch (fnErr) {
      final details = fnErr.details;
      if (details is Map && details['message'] != null) {
        return details['message'].toString();
      }
      return fnErr.reasonPhrase ?? 'Edge Function error (${fnErr.status})';
    } catch (e) {
      return 'Error resending email: $e';
    } finally {
      _isMutatingUser = false;
      notifyListeners();
    }
  }

  /// Fetch all contacts for Excel export (optionally scoped to a specific user).
  Future<List<ContactModel>> fetchAllContactsForExport({String? userId}) async {
    final targetUserId = userId ?? _selectedUserId;
    var query = _supabase
        .from('contacts')
        .select('*, business_cards(id, original_image, back_image)');
    if (targetUserId != null && targetUserId.isNotEmpty) {
      query = query.eq('user_id', targetUserId);
    }
    final rows = await query.order('created_at', ascending: !_sortDescending);
    return (rows as List)
        .map((e) => ContactModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/scanner/models/business_card_model.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/dashboard/models/dashboard_stats_model.dart';

class DashboardProvider with ChangeNotifier {
  SupabaseClient get _supabase => SupabaseConfig.client;

  DashboardStatsModel _stats = DashboardStatsModel();
  List<ContactModel> _recentContacts = [];
  List<BusinessCardModel> _recentCards = [];
  bool _isLoading = false;
  String? _errorMessage;

  DashboardStatsModel get stats => _stats;
  List<ContactModel> get recentContacts => _recentContacts;
  List<BusinessCardModel> get recentCards => _recentCards;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Fetch dashboard stats and recent activity from Supabase in parallel
  Future<void> fetchDashboardData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('Not authenticated');
      }

      final results = await Future.wait<dynamic>([
        _supabase.rpc('get_dashboard_stats'),
        _supabase
            .from('contacts')
            .select('*, business_cards(id, original_image, back_image)')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(5),
        _supabase
            .from('business_cards')
            .select()
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(5),
      ]);

      // Process Stats
      final statsData = results[0];
      if (statsData is Map<String, dynamic>) {
        _stats = DashboardStatsModel.fromJson(statsData);
      }

      // Process Recent Contacts
      final recentContactRows = results[1] as List;
      _recentContacts = recentContactRows
          .map((e) => ContactModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      // Process Recent Business Cards
      final recentCardRows = results[2] as List;
      _recentCards = recentCardRows
          .map((e) => BusinessCardModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      debugPrint('[DashboardProvider Error]: $e');
      _errorMessage = 'Could not refresh dashboard data.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/subscription/models/subscription_models.dart';

class SubscriptionProvider with ChangeNotifier {
  static const String featureBatchScanning = 'batch_scanning';
  static const String featureExcelExport = 'advanced_excel_export';
  static const String featurePremiumAnalytics = 'premium_analytics';
  static const String featureAdvancedFilters = 'advanced_contact_filters';
  static const String featureExpoFinder = 'expo_finder_access';
  static const String featureExpoReminders = 'expo_reminders_save';

  SupabaseClient get _supabase => SupabaseConfig.client;

  List<SubscriptionPlanModel> _plans = [];
  UserSubscriptionModel? _subscription;
  List<UserEntitlementModel> _entitlements = [];
  List<UserPaymentModel> _payments = [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isProcessingPayment = false;
  String? _errorMessage;

  List<SubscriptionPlanModel> get plans => _plans;
  UserSubscriptionModel? get subscription => _subscription;
  List<UserEntitlementModel> get entitlements => _entitlements;
  List<UserPaymentModel> get payments => _payments;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isProcessingPayment => _isProcessingPayment;
  String? get errorMessage => _errorMessage;

  bool get hasActivePremium => _subscription?.isActive == true;

  void clear() {
    _subscription = null;
    _entitlements = [];
    _payments = [];
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }

  bool hasFeature(String featureKey) {
    // Before initial fetch completes, avoid falsely locking UI while loading.
    if (!_hasLoaded) return true;
    return _entitlements.any((e) => e.featureKey == featureKey && e.isEnabled);
  }

  UserEntitlementModel? entitlementFor(String featureKey) {
    for (final e in _entitlements) {
      if (e.featureKey == featureKey) return e;
    }
    return null;
  }

  int get batchScanLimit {
    final ent = entitlementFor(featureBatchScanning);
    if (ent?.usageLimit != null && ent!.usageLimit! > 0) {
      return ent.usageLimit!;
    }
    return 25;
  }

  Map<String, String>? get _authHeaders {
    final token = _supabase.auth.currentSession?.accessToken;
    return token != null ? {'Authorization': 'Bearer $token'} : null;
  }

  Future<void> fetchPlans() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final rows = await _supabase
          .from('subscription_plans')
          .select('*')
          .eq('is_active', true)
          .order('monthly_price', ascending: true);

      _plans = (rows as List)
          .map((e) => SubscriptionPlanModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      _errorMessage = 'Failed to load plans: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchMySubscription() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _supabase.functions.invoke(
        'get-my-subscription',
        headers: _authHeaders,
      );

      final data = res.data;
      if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
        _subscription = data['subscription'] is Map
            ? UserSubscriptionModel.fromJson(
                Map<String, dynamic>.from(data['subscription'] as Map),
              )
            : null;
        _entitlements = (data['entitlements'] as List? ?? const [])
            .map((e) => UserEntitlementModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _payments = (data['payments'] as List? ?? const [])
            .map((e) => UserPaymentModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _hasLoaded = true;
      }
    } catch (e) {
      _errorMessage = 'Failed to load subscription: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> createPaymentOrder({
    required String planId,
    required String billingCycle,
  }) async {
    _isProcessingPayment = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _supabase.functions.invoke(
        'create-payment-order',
        headers: _authHeaders,
        body: {
          'planId': planId,
          'billingCycle': billingCycle,
        },
      );

      final data = res.data;
      if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data);
      }
      final msg = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'Failed to initiate payment order.';
      throw Exception(msg);
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = (details is Map && details['message'] != null)
          ? details['message'].toString()
          : (e.reasonPhrase ?? 'Failed to create payment order.');
      throw Exception(msg);
    } finally {
      _isProcessingPayment = false;
      notifyListeners();
    }
  }

  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    _isProcessingPayment = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _supabase.functions.invoke(
        'verify-payment',
        headers: _authHeaders,
        body: {
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      );

      final data = res.data;
      if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
        await fetchMySubscription();
        return;
      }
      final msg = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'Payment verification failed.';
      throw Exception(msg);
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = (details is Map && details['message'] != null)
          ? details['message'].toString()
          : (e.reasonPhrase ?? 'Payment verification failed.');
      throw Exception(msg);
    } finally {
      _isProcessingPayment = false;
      notifyListeners();
    }
  }
}

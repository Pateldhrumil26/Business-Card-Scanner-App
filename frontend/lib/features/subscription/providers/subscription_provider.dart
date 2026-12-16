import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/features/subscription/models/subscription_models.dart';

class SubscriptionProvider with ChangeNotifier {
  static const String featureBatchScanning = 'batch_scanning';
  static const String featureExcelExport = 'advanced_excel_export';
  static const String featurePremiumAnalytics = 'premium_analytics';
  static const String featureExpoFinder = 'expo_finder_access';
  static const String featureExpoReminders = 'expo_reminders_save';
  static const String featureMonthlyScanLimit = 'monthly_scan_limit';

  static const Set<String> validFeatureKeys = {
    featureBatchScanning,
    featureExcelExport,
    featurePremiumAnalytics,
    featureExpoFinder,
    featureExpoReminders,
  };

  static String featureLabel(String key) {
    const labels = <String, String>{
      featureBatchScanning: 'Batch Card Scanning',
      featureExcelExport: 'Advanced Excel (.xlsx) Export',
      featurePremiumAnalytics: 'Premium Dashboard Analytics',
      featureExpoFinder: 'Live Business Expo Detail',
      featureExpoReminders: 'Save Expos, Reminders & Calendar',
    };
    return labels[key] ??
        key
            .split('_')
            .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
  }

  SupabaseClient get _supabase => SupabaseConfig.client;

  List<SubscriptionPlanModel> _plans = [];
  UserSubscriptionModel? _subscription;
  List<UserEntitlementModel> _entitlements = [];
  List<UserPaymentModel> _payments = [];
  int _monthlyScansUsed = 0;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isProcessingPayment = false;
  String? _errorMessage;

  List<SubscriptionPlanModel> get plans => _plans;
  UserSubscriptionModel? get subscription => _subscription;
  List<UserEntitlementModel> get entitlements => _entitlements;
  bool get isAnnualSubscription =>
      hasActivePremium &&
      _subscription?.billingCycle.trim().toLowerCase() == 'annual';

  int get activeCycleScanLimit =>
      isAnnualSubscription ? annualScanLimit : monthlyScanLimit;

  List<UserPaymentModel> get payments => _payments;
  int get monthlyScansUsed => _monthlyScansUsed;
  int get remainingMonthlyScans =>
      (activeCycleScanLimit - _monthlyScansUsed).clamp(0, activeCycleScanLimit);
  bool get hasReachedMonthlyScanLimit =>
      _hasLoaded &&
      activeCycleScanLimit > 0 &&
      _monthlyScansUsed >= activeCycleScanLimit;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isProcessingPayment => _isProcessingPayment;
  String? get errorMessage => _errorMessage;

  bool get hasActivePremium =>
      _subscription?.isActive == true &&
      _subscription!.planName.trim().toLowerCase() != 'free';

  void clear() {
    _subscription = null;
    _entitlements = [];
    _payments = [];
    _monthlyScansUsed = 0;
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }

  void incrementMonthlyScansUsed([int count = 1]) {
    if (count <= 0) return;
    _monthlyScansUsed += count;
    notifyListeners();
  }

  Future<int> fetchMonthlyScansUsed() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      _monthlyScansUsed = 0;
      return 0;
    }
    try {
      final now = DateTime.now().toUtc();
      final periodStart = isAnnualSubscription && _subscription?.startDate != null
          ? _subscription!.startDate!.toUtc().toIso8601String()
          : (isAnnualSubscription
              ? DateTime.utc(now.year, 1, 1).toIso8601String()
              : DateTime.utc(now.year, now.month, 1).toIso8601String());
      final rows = await _supabase
          .from('business_cards')
          .select('id')
          .eq('user_id', userId)
          .gte('created_at', periodStart);
      _monthlyScansUsed = (rows as List).length;
    } catch (e) {
      debugPrint('[Fetch Monthly Scans Used Error]: $e');
    }
    return _monthlyScansUsed;
  }

  @visibleForTesting
  void setTestState({
    List<SubscriptionPlanModel>? plans,
    UserSubscriptionModel? subscription,
    List<UserEntitlementModel>? entitlements,
    bool hasLoaded = true,
  }) {
    if (plans != null) _plans = plans;
    _subscription = subscription;
    if (entitlements != null) {
      _entitlements = entitlements
          .where((e) => validFeatureKeys.contains(e.featureKey))
          .toList();
    }
    _hasLoaded = hasLoaded;
    notifyListeners();
  }

  bool hasFeature(String featureKey) {
    if (!_hasLoaded) return false;
    final plan = currentPlanModel;
    if (plan != null) {
      return plan.features.contains(featureKey);
    }
    return _entitlements.any((e) => e.featureKey == featureKey && e.isEnabled);
  }

  UserEntitlementModel? entitlementFor(String featureKey) {
    for (final e in _entitlements) {
      if (e.featureKey == featureKey) return e;
    }
    return null;
  }

  SubscriptionPlanModel? get currentPlanModel {
    if (hasActivePremium && _subscription?.planId != null) {
      for (final p in _plans) {
        if (p.id == _subscription!.planId) return p;
      }
    }
    for (final p in _plans) {
      if (p.monthlyPrice == 0 && p.isActive) return p;
    }
    return null;
  }

  List<String> get activeFeatureKeys {
    if (!_hasLoaded) return const [];
    return validFeatureKeys.where(hasFeature).toList();
  }

  int get monthlyScanLimit {
    final planVal = currentPlanModel?.limits['monthly_scans'];
    if (planVal is num && planVal > 0) return planVal.toInt();
    for (final e in _entitlements) {
      if (e.featureKey != featureBatchScanning &&
          e.usageLimit != null &&
          e.usageLimit! > 0) {
        return e.usageLimit!;
      }
    }
    return hasActivePremium ? 500 : 15;
  }

  int get annualScanLimit {
    final planVal = currentPlanModel?.limits['annual_scans'];
    if (planVal is num && planVal > 0) return planVal.toInt();
    return monthlyScanLimit * 12;
  }

  int get batchScanLimit {
    if (isAnnualSubscription) {
      final annualBatchVal = currentPlanModel?.limits['annual_batch_limit'];
      if (annualBatchVal is num && annualBatchVal > 0) {
        return annualBatchVal.toInt();
      }
    }
    final planVal = currentPlanModel?.limits['batch_limit'];
    if (planVal is num && planVal > 0) return planVal.toInt();
    final ent = entitlementFor(featureBatchScanning);
    if (ent?.usageLimit != null && ent!.usageLimit! > 0) {
      return ent.usageLimit!;
    }
    return hasActivePremium ? 25 : 1;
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
            .where((e) => validFeatureKeys.contains(e.featureKey))
            .toList();
        _payments = (data['payments'] as List? ?? const [])
            .map((e) => UserPaymentModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        try {
          final rows = await _supabase
              .from('subscription_plans')
              .select('*')
              .eq('is_active', true)
              .order('monthly_price', ascending: true);
          _plans = (rows as List)
              .map((e) => SubscriptionPlanModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        } catch (_) {}
        await fetchMonthlyScansUsed();
        _hasLoaded = true;
      } else {
        _errorMessage = (data is Map && data['message'] != null)
            ? data['message'].toString()
            : 'Failed to load subscription (status ${res.status}).';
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

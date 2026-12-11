class SubscriptionPlanModel {
  final String id;
  final String name;
  final String description;
  final double monthlyPrice;
  final double annualPrice;
  final List<String> features;
  final Map<String, dynamic> limits;
  final bool isActive;

  SubscriptionPlanModel({
    required this.id,
    required this.name,
    required this.description,
    required this.monthlyPrice,
    required this.annualPrice,
    this.features = const [],
    this.limits = const {},
    this.isActive = true,
  });

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'] as List? ?? const [];
    final rawLimits = json['limits'] is Map
        ? Map<String, dynamic>.from(json['limits'] as Map)
        : <String, dynamic>{};

    return SubscriptionPlanModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      monthlyPrice: double.tryParse((json['monthly_price'] ?? 0).toString()) ?? 0,
      annualPrice: double.tryParse((json['annual_price'] ?? 0).toString()) ?? 0,
      features: rawFeatures.map((e) => e.toString()).toList(),
      limits: rawLimits,
      isActive: json['is_active'] != false,
    );
  }
}

class UserSubscriptionModel {
  final String id;
  final String? planId;
  final String planName;
  final String billingCycle;
  final double amountPaid;
  final String status;
  final DateTime? startDate;
  final DateTime? expiryDate;
  final bool isManual;

  UserSubscriptionModel({
    required this.id,
    this.planId,
    required this.planName,
    required this.billingCycle,
    required this.amountPaid,
    required this.status,
    this.startDate,
    this.expiryDate,
    this.isManual = false,
  });

  bool get isActive =>
      status == 'active' &&
      (expiryDate == null || expiryDate!.isAfter(DateTime.now().toUtc()));

  factory UserSubscriptionModel.fromJson(Map<String, dynamic> json) {
    final planObj = json['subscription_plans'];
    final planName = (json['plan_name_snapshot'] ??
            (planObj is Map ? planObj['name'] : null) ??
            'Free Plan')
        .toString();

    return UserSubscriptionModel(
      id: (json['id'] ?? '').toString(),
      planId: json['plan_id']?.toString(),
      planName: planName,
      billingCycle: (json['billing_cycle'] ?? 'monthly').toString(),
      amountPaid: double.tryParse((json['amount_paid'] ?? 0).toString()) ?? 0,
      status: (json['status'] ?? 'free').toString(),
      startDate: json['start_date'] != null
          ? DateTime.tryParse(json['start_date'].toString())
          : null,
      expiryDate: json['expiry_date'] != null
          ? DateTime.tryParse(json['expiry_date'].toString())
          : null,
      isManual: json['is_manual'] == true,
    );
  }
}

class UserEntitlementModel {
  final String featureKey;
  final bool isEnabled;
  final int? usageLimit;
  final DateTime? validUntil;
  final String source;

  UserEntitlementModel({
    required this.featureKey,
    required this.isEnabled,
    this.usageLimit,
    this.validUntil,
    this.source = 'free',
  });

  factory UserEntitlementModel.fromJson(Map<String, dynamic> json) {
    return UserEntitlementModel(
      featureKey: (json['feature_key'] ?? '').toString(),
      isEnabled: json['is_enabled'] == true,
      usageLimit: json['usage_limit'] is num ? (json['usage_limit'] as num).toInt() : null,
      validUntil: json['valid_until'] != null
          ? DateTime.tryParse(json['valid_until'].toString())
          : null,
      source: (json['source'] ?? 'free').toString(),
    );
  }
}

class UserPaymentModel {
  final String id;
  final String planName;
  final String billingCycle;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final double amount;
  final String currency;
  final String paymentMethod;
  final String status;
  final DateTime? paidAt;
  final DateTime? createdAt;

  UserPaymentModel({
    required this.id,
    required this.planName,
    required this.billingCycle,
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.status,
    this.paidAt,
    this.createdAt,
  });

  factory UserPaymentModel.fromJson(Map<String, dynamic> json) {
    return UserPaymentModel(
      id: (json['id'] ?? '').toString(),
      planName: (json['plan_name_snapshot'] ?? '').toString(),
      billingCycle: (json['billing_cycle'] ?? 'monthly').toString(),
      razorpayOrderId: (json['razorpay_order_id'] ?? '').toString(),
      razorpayPaymentId: (json['razorpay_payment_id'] ?? '').toString(),
      amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0,
      currency: (json['currency'] ?? 'INR').toString(),
      paymentMethod: (json['payment_method'] ?? '').toString(),
      status: (json['status'] ?? 'created').toString(),
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

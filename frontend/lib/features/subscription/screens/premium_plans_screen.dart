import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/subscription/models/subscription_models.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/widgets/app_skeleton.dart';
import 'package:frontend/features/subscription/screens/razorpay_web_stub.dart'
    if (dart.library.js_interop) 'razorpay_web_impl.dart';

class PremiumPlansScreen extends StatefulWidget {
  const PremiumPlansScreen({super.key});

  @override
  State<PremiumPlansScreen> createState() => _PremiumPlansScreenState();
}

class _PremiumPlansScreenState extends State<PremiumPlansScreen> {
  Razorpay? _razorpay;
  String _billingCycle = 'monthly';
  String? _pendingOrderId;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final subProvider = Provider.of<SubscriptionProvider>(context, listen: false);
      subProvider.fetchPlans();
      subProvider.fetchMySubscription();
    });
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final orderId = response.orderId ?? _pendingOrderId ?? '';
    final paymentId = response.paymentId ?? '';
    final signature = response.signature ?? '';
    await _verifyAndActivate(orderId, paymentId, signature);
  }

  Future<void> _verifyAndActivate(
    String orderId,
    String paymentId,
    String signature,
  ) async {

    if (orderId.isEmpty || paymentId.isEmpty || signature.isEmpty) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Incomplete payment response from Razorpay.', isError: true);
      }
      return;
    }

    try {
      final subProvider = Provider.of<SubscriptionProvider>(context, listen: false);
      await subProvider.verifyPayment(
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Premium Activated'),
          content: const Text(
            'Your payment has been verified and your ScanX Premium subscription is now active!',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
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

  void _handlePaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    Helpers.showSnackBar(
      context,
      response.message ?? 'Payment cancelled or failed.',
      isError: true,
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    Helpers.showSnackBar(
      context,
      'External wallet selected: ${response.walletName ?? ''}',
    );
  }

  Future<void> _startPurchase(SubscriptionPlanModel plan) async {
    final subProvider = Provider.of<SubscriptionProvider>(context, listen: false);
    final user = Provider.of<AuthProvider>(context, listen: false).user;

    try {
      final orderData = await subProvider.createPaymentOrder(
        planId: plan.id,
        billingCycle: _billingCycle,
      );

      final orderId = (orderData['orderId'] ?? '').toString();
      final keyId = (orderData['keyId'] ?? '').toString();
      final amountPaise = orderData['amountInPaise'] ?? 0;

      _pendingOrderId = orderId;

      final options = {
        'key': keyId,
        'amount': amountPaise,
        'currency': 'INR',
        'name': 'ScanX',
        'description': '${plan.name} (${_billingCycle == 'annual' ? 'Annual' : 'Monthly'})',
        'order_id': orderId,
        'prefill': {
          'name': user?.name ?? '',
          'email': user?.email ?? '',
          'contact': user?.mobile ?? '',
        },
        'theme': {'color': '#056BEB'},
      };

      if (kIsWeb) {
        await openRazorpayWebCheckout(
          options: options,
          onSuccess: (rzpOrderId, rzpPaymentId, rzpSignature) {
            _verifyAndActivate(
              rzpOrderId.isNotEmpty ? rzpOrderId : orderId,
              rzpPaymentId,
              rzpSignature,
            );
          },
          onError: (message) {
            if (mounted) {
              Helpers.showSnackBar(context, message, isError: true);
            }
          },
        );
      } else {
        _razorpay?.open(options);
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

  int _annualSavingsPercent(SubscriptionPlanModel plan) {
    final overrideVal = plan.limits['annual_save_percent'];
    if (overrideVal is num && overrideVal > 0) {
      return overrideVal.round();
    }
    if (plan.monthlyPrice <= 0 || plan.annualPrice <= 0) return 0;
    final yearlyAtMonthlyRate = plan.monthlyPrice * 12;
    if (plan.annualPrice >= yearlyAtMonthlyRate) return 0;
    return (((yearlyAtMonthlyRate - plan.annualPrice) / yearlyAtMonthlyRate) *
            100)
        .round();
  }

  @override
  Widget build(BuildContext context) {
    final subProvider = Provider.of<SubscriptionProvider>(context);
    final currentSub = subProvider.subscription;
    final plans = subProvider.plans;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Upgrade to ScanX Premium'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            subProvider.fetchPlans(),
            subProvider.fetchMySubscription(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Billing Cycle Toggle
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _cycleTab(
                        label: 'Monthly',
                        selected: _billingCycle == 'monthly',
                        onTap: () => setState(() => _billingCycle = 'monthly'),
                      ),
                    ),
                    Expanded(
                      child: _cycleTab(
                        label: 'Annual',
                        selected: _billingCycle == 'annual',
                        onTap: () => setState(() => _billingCycle = 'annual'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (subProvider.isLoading && plans.isEmpty)
                const AppPlansSkeleton()
              else if (plans.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'No premium plans are currently available.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                ...plans.map((plan) {
                  final isCurrent = (subProvider.hasActivePremium &&
                          currentSub?.planId == plan.id) ||
                      (!subProvider.hasActivePremium && plan.monthlyPrice == 0);
                  final paidPlans =
                      plans.where((p) => p.monthlyPrice > 0).toList();
                  final isPopular = !isCurrent &&
                      paidPlans.isNotEmpty &&
                      plan.id == paidPlans.first.id;
                  final price = _billingCycle == 'annual'
                      ? plan.annualPrice
                      : plan.monthlyPrice;
                  final monthlyScans = plan.limits['monthly_scans'];
                  final annualScans = plan.limits['annual_scans'] ??
                      (monthlyScans is num ? monthlyScans.toInt() * 12 : null);
                  final monthlyBatchLimit = plan.limits['batch_limit'];
                  final annualBatchLimit =
                      plan.limits['annual_batch_limit'] ?? monthlyBatchLimit;
                  final cycleBatchLimit = _billingCycle == 'annual'
                      ? annualBatchLimit
                      : monthlyBatchLimit;
                  final hasBatch = plan.features.contains(
                        SubscriptionProvider.featureBatchScanning,
                      ) &&
                      (cycleBatchLimit is num && cycleBatchLimit > 1);
                  final cycleScans = _billingCycle == 'annual'
                      ? annualScans
                      : monthlyScans;
                  final cycleSuffix =
                      _billingCycle == 'annual' ? 'scans/year' : 'scans/month';
                  final validFeatures = plan.features
                      .where(
                        (f) => SubscriptionProvider.validFeatureKeys.contains(f),
                      )
                      .map(_formatFeatureName)
                      .toList();
                  final displayFeatures = validFeatures.isNotEmpty
                      ? validFeatures
                      : (plan.monthlyPrice == 0
                          ? const [
                              'Single business card scanning',
                              'Basic contact export',
                            ]
                          : const <String>[]);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isPopular || (isCurrent && plan.monthlyPrice > 0)
                            ? AppColors.brandBlue
                            : AppColors.border,
                        width: isPopular || (isCurrent && plan.monthlyPrice > 0)
                            ? 1.8
                            : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                plan.name,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 15,
                                      color: AppColors.success,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      'Current Plan',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (isPopular)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.star_rounded,
                                      size: 15,
                                      color: AppColors.brandBlue,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Most Popular',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        if (plan.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            plan.description,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '₹${price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _billingCycle == 'annual' ? '/ year' : '/ month',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (_billingCycle == 'annual' &&
                                _annualSavingsPercent(plan) > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Save ${_annualSavingsPercent(plan)}%',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              'Monthly: ₹${plan.monthlyPrice.toStringAsFixed(0)}  •  Annual: ₹${plan.annualPrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                            if (_billingCycle == 'monthly' &&
                                _annualSavingsPercent(plan) > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  'Save ${_annualSavingsPercent(plan)}%',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (cycleScans != null || hasBatch) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 16,
                                  color: AppColors.brandBlue,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Limits: ${cycleScans ?? 'Unlimited'} $cycleSuffix'
                                    '${hasBatch ? ' • Batch up to $cycleBatchLimit cards' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (displayFeatures.isNotEmpty) ...[
                          const Divider(height: 26, color: AppColors.borderLight),
                          ...displayFeatures.map(
                            (label) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFDCFCE7),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.check_rounded,
                                      color: Color(0xFF16A34A),
                                      size: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        if (price <= 0)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: OutlinedButton(
                              onPressed: null,
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                currentSub?.isActive == true
                                    ? 'Included Free Tier'
                                    : 'Current Plan (Free)',
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: subProvider.isProcessingPayment
                                  ? null
                                  : () => _startPurchase(plan),
                              child: subProvider.isProcessingPayment
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isCurrent
                                          ? 'Renew / Extend (${_billingCycle == 'annual' ? 'Annual' : 'Monthly'})'
                                          : 'Upgrade Now • ₹${price.toStringAsFixed(0)}',
                                    ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cycleTab({
    required String label,
    String? badgeText,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.2)
                      : const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatFeatureName(String key) {
    return SubscriptionProvider.featureLabel(key);
  }
}

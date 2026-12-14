import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/subscription/models/subscription_models.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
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
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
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
                        label: 'Annual (Best Value)',
                        selected: _billingCycle == 'annual',
                        onTap: () => setState(() => _billingCycle = 'annual'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (subProvider.isLoading && plans.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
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
                  final isCurrent = currentSub?.isActive == true &&
                      currentSub?.planId == plan.id;
                  final price = _billingCycle == 'annual'
                      ? plan.annualPrice
                      : plan.monthlyPrice;
                  final monthlyScans = plan.limits['monthly_scans'];
                  final batchLimit = plan.limits['batch_limit'];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isCurrent ? AppColors.brandBlue : AppColors.border,
                        width: isCurrent ? 1.8 : 1,
                      ),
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
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Current Plan',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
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
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Monthly: ₹${plan.monthlyPrice.toStringAsFixed(0)}  •  Annual: ₹${plan.annualPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        if (monthlyScans != null || batchLimit != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Limits: ${monthlyScans ?? 'Unlimited'} scans/month • Batch up to ${batchLimit ?? 25} cards',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        ...plan.features.map(
                          (f) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.success,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _formatFeatureName(f),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (price <= 0)
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: null,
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
                            child: ElevatedButton(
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
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  String _formatFeatureName(String key) {
    const labels = <String, String>{
      'batch_scanning': 'Batch Card Scanning',
      'advanced_excel_export': 'Advanced Excel (.xlsx) Export',
      'premium_analytics': 'Premium Dashboard Analytics',
      'advanced_contact_filters': 'Folders & Advanced Contact Filters',
      'expo_finder_access': 'Live Business Expo Finder & Map',
      'expo_reminders_save': 'Save Expos, Reminders & Calendar',
    };
    return labels[key] ??
        key
            .split('_')
            .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
  }
}

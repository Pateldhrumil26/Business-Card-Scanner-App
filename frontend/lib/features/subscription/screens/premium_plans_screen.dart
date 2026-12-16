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
  late final PageController _pageCtrl;
  int _activePlanIdx = 1;
  bool _initialPageSet = false;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(viewportFraction: 0.80, initialPage: 1);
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
    _pageCtrl.dispose();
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

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _fmtDate(DateTime? dt) {
    if (dt == null) return '—';
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')} ${_months[l.month - 1]} ${l.year}';
  }

  IconData _featureIcon(String key) {
    switch (key) {
      case SubscriptionProvider.featureBatchScanning:
        return Icons.layers_rounded;
      case SubscriptionProvider.featureExcelExport:
        return Icons.table_chart_rounded;
      case SubscriptionProvider.featurePremiumAnalytics:
        return Icons.bar_chart_rounded;
      case SubscriptionProvider.featureExpoFinder:
        return Icons.event_available_rounded;
      case SubscriptionProvider.featureExpoReminders:
        return Icons.notifications_active_rounded;
      default:
        return Icons.check_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subProvider = Provider.of<SubscriptionProvider>(context);
    final currentSub = subProvider.subscription;
    final plans = subProvider.plans;

    if (!_initialPageSet && plans.isNotEmpty) {
      _initialPageSet = true;
      final defaultIdx = plans.length >= 3
          ? 2
          : (plans.indexWhere((p) => p.monthlyPrice > 0) != -1
              ? plans.indexWhere((p) => p.monthlyPrice > 0)
              : 0);
      _activePlanIdx = defaultIdx.clamp(0, plans.length - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageCtrl.hasClients) {
          _pageCtrl.jumpToPage(_activePlanIdx);
        }
      });
    }

    final safeIdx = plans.isEmpty ? 0 : _activePlanIdx.clamp(0, plans.length - 1);
    final selectedPlan = plans.isNotEmpty ? plans[safeIdx] : null;
    final selectedIsCurrent = selectedPlan != null &&
        ((subProvider.hasActivePremium &&
                currentSub?.planId == selectedPlan.id) ||
            (!subProvider.hasActivePremium && selectedPlan.monthlyPrice == 0));
    final selectedPrice = selectedPlan == null
        ? 0.0
        : (_billingCycle == 'annual'
            ? selectedPlan.annualPrice
            : selectedPlan.monthlyPrice);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Upgrade to ScanX Premium'),
      ),
      body: Column(
        children: [
          // Top Billing Toggle + Swipe Hint
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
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
                if (plans.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 15,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Swipe to compare plans • ${plans.length} available',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Center Swipeable Carousel
          Expanded(
            child: subProvider.isLoading && plans.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: AppPlansSkeleton(),
                  )
                : plans.isEmpty
                    ? Center(
                        child: Container(
                          margin: const EdgeInsets.all(20),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'No premium plans are currently available.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: PageView.builder(
                              controller: _pageCtrl,
                              itemCount: plans.length,
                              onPageChanged: (idx) {
                                setState(() => _activePlanIdx = idx);
                              },
                              itemBuilder: (_, idx) {
                                final plan = plans[idx];
                                final isCenter = idx == safeIdx;
                                final isCurrent = (subProvider.hasActivePremium &&
                                        currentSub?.planId == plan.id) ||
                                    (!subProvider.hasActivePremium &&
                                        plan.monthlyPrice == 0);
                                final isRecommended =
                                    idx == plans.length - 1 && plan.monthlyPrice > 0;

                                return AnimatedScale(
                                  scale: isCenter ? 1.0 : 0.92,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: AnimatedOpacity(
                                    opacity: isCenter ? 1.0 : 0.72,
                                    duration: const Duration(milliseconds: 220),
                                    child: GestureDetector(
                                      onTap: isCenter
                                          ? null
                                          : () => _pageCtrl.animateToPage(
                                                idx,
                                                duration: const Duration(
                                                  milliseconds: 280,
                                                ),
                                                curve: Curves.easeOutCubic,
                                              ),
                                      child: _buildSwipePlanCard(
                                        plan: plan,
                                        isCurrent: isCurrent,
                                        isRecommended: isRecommended,
                                        isCenter: isCenter,
                                        expiryDate: isCurrent &&
                                                subProvider.hasActivePremium
                                            ? currentSub?.expiryDate
                                            : null,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (plans.length > 1)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, bottom: 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                  plans.length,
                                  (i) {
                                    final isSel = i == safeIdx;
                                    return AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      margin: const EdgeInsets.symmetric(horizontal: 3),
                                      width: isSel ? 18 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? AppColors.brandBlue
                                            : const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
          ),

          // Sticky Bottom CTA Bar
          if (selectedPlan != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0A0F172A),
                    blurRadius: 12,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedPrice <= 0)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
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
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: subProvider.isProcessingPayment
                              ? null
                              : () => _startPurchase(selectedPlan),
                          child: subProvider.isProcessingPayment
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      selectedIsCurrent
                                          ? 'Renew ${selectedPlan.name} • ₹${selectedPrice.toStringAsFixed(0)}/${_billingCycle == 'annual' ? 'yr' : 'mo'}'
                                          : 'Upgrade to ${selectedPlan.name} • ₹${selectedPrice.toStringAsFixed(0)}/${_billingCycle == 'annual' ? 'yr' : 'mo'}',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.chevron_right_rounded, size: 20),
                                  ],
                                ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Cancel anytime • Razorpay secured • Instant activation',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSwipePlanCard({
    required SubscriptionPlanModel plan,
    required bool isCurrent,
    required bool isRecommended,
    required bool isCenter,
    DateTime? expiryDate,
  }) {
    final isAnnual = _billingCycle == 'annual';
    final price = isAnnual ? plan.annualPrice : plan.monthlyPrice;
    final monthlyScans = plan.limits['monthly_scans'];
    final annualScans = plan.limits['annual_scans'] ??
        (monthlyScans is num ? monthlyScans.toInt() * 12 : null);
    final monthlyBatchLimit = plan.limits['batch_limit'];
    final annualBatchLimit =
        plan.limits['annual_batch_limit'] ?? monthlyBatchLimit;
    final cycleBatchLimit = isAnnual ? annualBatchLimit : monthlyBatchLimit;
    final hasBatch = plan.features.contains(
          SubscriptionProvider.featureBatchScanning,
        ) &&
        (cycleBatchLimit is num && cycleBatchLimit > 1);
    final cycleScans = isAnnual ? annualScans : monthlyScans;
    final cycleSuffix = isAnnual ? 'scans/year' : 'scans/month';
    final savePct = _annualSavingsPercent(plan);

    final validFeatures = plan.features
        .where((f) => SubscriptionProvider.validFeatureKeys.contains(f))
        .toList();

    const isBlueCard = true;
    const primaryText = Colors.white;
    final secondaryText = Colors.white.withValues(alpha: 0.85);
    final mutedText = Colors.white.withValues(alpha: 0.80);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isBlueCard ? null : AppColors.surface,
        gradient: isBlueCard ? AppColors.heroGradient : null,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isCurrent
              ? const Color(0xFF10B981)
              : isRecommended
                  ? const Color(0xFFF59E0B)
                  : AppColors.brandBlue.withValues(alpha: 0.45),
          width: isCenter ? 2.5 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isBlueCard
                ? const Color(0x332563EB)
                : isCenter
                    ? const Color(0x140F172A)
                    : const Color(0x0A0F172A),
            blurRadius: isCenter ? 24 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Ribbon for Recommended / Current Plan (distinct highlight colors)
          if (isRecommended || isCurrent)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
              decoration: BoxDecoration(
                gradient: isCurrent
                    ? const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                      )
                    : const LinearGradient(
                        colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                      ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isCurrent
                        ? Icons.check_circle_rounded
                        : Icons.star_rounded,
                    size: 14,
                    color: isCurrent ? Colors.white : AppColors.primaryDark,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isRecommended
                        ? (isCurrent
                            ? 'CURRENT PLAN • BEST VALUE'
                            : 'RECOMMENDED • BEST VALUE')
                        : 'CURRENT PLAN',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: isCurrent ? Colors.white : AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan.name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                  if (plan.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      plan.description,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: secondaryText,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Price Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '₹${price.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isAnnual ? '/ year' : '/ month',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                      if (isAnnual && savePct > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isBlueCard
                                ? Colors.white.withValues(alpha: 0.2)
                                : AppColors.greenTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Save $savePct%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isBlueCard
                                  ? Colors.white
                                  : AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Monthly: ₹${plan.monthlyPrice.toStringAsFixed(0)} • Annual: ₹${plan.annualPrice.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedText,
                          ),
                        ),
                      ),
                      if (!isAnnual && savePct > 0) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: isBlueCard
                                ? Colors.white.withValues(alpha: 0.2)
                                : AppColors.greenTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Save $savePct%',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isBlueCard
                                  ? Colors.white
                                  : AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Limits Pill
                  if (cycleScans != null || hasBatch) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isBlueCard
                            ? Colors.white.withValues(alpha: 0.16)
                            : AppColors.blueTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isBlueCard
                              ? Colors.white.withValues(alpha: 0.22)
                              : AppColors.brandBlue.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 15,
                            color:
                                isBlueCard ? Colors.white : AppColors.brandBlue,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              '${cycleScans ?? 'Unlimited'} $cycleSuffix'
                              '${hasBatch ? ' • Batch up to $cycleBatchLimit cards' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color:
                                    isBlueCard ? Colors.white : AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (expiryDate != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isBlueCard
                            ? Colors.white.withValues(alpha: 0.18)
                            : AppColors.greenTint,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            size: 14,
                            color:
                                isBlueCard ? Colors.white : AppColors.success,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Active • Expires ${_fmtDate(expiryDate)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  isBlueCard ? Colors.white : AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  Divider(
                    height: 24,
                    color: isBlueCard
                        ? Colors.white.withValues(alpha: 0.22)
                        : AppColors.borderLight,
                  ),

                  // Feature Rows
                  if (validFeatures.isNotEmpty)
                    ...validFeatures.map(
                      (fk) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: isBlueCard
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : AppColors.blueTint,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                _featureIcon(fk),
                                size: 14,
                                color: isBlueCard
                                    ? Colors.white
                                    : AppColors.brandBlue,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _formatFeatureName(fk),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (plan.monthlyPrice == 0) ...[
                    for (final label in const [
                      'Single business card scanning',
                      'Basic contact export',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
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
    return SubscriptionProvider.featureLabel(key);
  }
}

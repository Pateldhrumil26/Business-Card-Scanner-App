import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/features/subscription/screens/premium_plans_screen.dart';

class SubscriptionDetailsScreen extends StatefulWidget {
  const SubscriptionDetailsScreen({super.key});

  @override
  State<SubscriptionDetailsScreen> createState() => _SubscriptionDetailsScreenState();
}

class _SubscriptionDetailsScreenState extends State<SubscriptionDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<SubscriptionProvider>(context, listen: false).fetchMySubscription();
    });
  }

  String _fmtDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return AppColors.success;
      case 'expired':
      case 'cancelled':
      case 'failed':
        return AppColors.error;
      case 'pending':
        return AppColors.warning;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subProvider = Provider.of<SubscriptionProvider>(context);
    final sub = subProvider.subscription;
    final activeFeatures = subProvider.activeFeatureKeys;
    final payments = subProvider.payments;
    final isFree = !subProvider.hasActivePremium;
    final status = isFree ? 'free' : (sub?.status ?? 'free');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Subscription'),
      ),
      body: RefreshIndicator(
        onRefresh: () => subProvider.fetchMySubscription(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Current Plan Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isFree ? 'Free Plan' : (sub?.planName ?? 'Free Plan'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(status).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _statusColor(status),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _infoRow(
                      'Subscription Amount',
                      isFree
                          ? '₹0 (Free)'
                          : '₹${sub!.amountPaid.toStringAsFixed(0)} (${sub.billingCycle})',
                    ),
                    _infoRow(
                      subProvider.isAnnualSubscription
                          ? 'Annual Scans Limit'
                          : 'Monthly Scans Limit',
                      subProvider.isAnnualSubscription
                          ? '${subProvider.annualScanLimit} scans / year'
                          : '${subProvider.monthlyScanLimit} scans / month',
                    ),
                    if (subProvider.hasFeature(SubscriptionProvider.featureBatchScanning) &&
                        subProvider.batchScanLimit > 1)
                      _infoRow(
                        'Batch Scan Limit',
                        '${subProvider.batchScanLimit} card(s) / batch',
                      ),
                    if (!isFree) ...[
                      _infoRow('Purchase Date', _fmtDate(sub?.startDate)),
                      _infoRow('Expiry Date', _fmtDate(sub?.expiryDate)),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const PremiumPlansScreen()),
                          );
                        },
                        icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                        label: Text(!isFree ? 'Upgrade / Renew Plan' : 'Upgrade to Premium'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Available Premium Features
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Available Premium Features',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (activeFeatures.isEmpty)
                      const Text(
                        'You are on the Free plan. Upgrade to Starter (₹50/mo) or ScanX Pro (₹100/mo) to unlock Batch Scanning, Excel Export, Analytics, and Live Business Expo Detail.',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                      )
                    else
                      ...activeFeatures.map(
                        (featureKey) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  SubscriptionProvider.featureLabel(featureKey),
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Payment History
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Payment History',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (payments.isEmpty)
                      const Text(
                        'No payments made yet.',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      )
                    else
                      ...payments.map(
                        (p) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${p.planName} (${p.billingCycle})',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                  ),
                                  Text(
                                    '₹${p.amount.toStringAsFixed(0)} • ${p.status.toUpperCase()}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      color: p.status == 'paid' ? AppColors.success : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _fmtDate(p.paidAt ?? p.createdAt),
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              if (p.razorpayPaymentId.isNotEmpty)
                                Text(
                                  'Payment ID: ${p.razorpayPaymentId}',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

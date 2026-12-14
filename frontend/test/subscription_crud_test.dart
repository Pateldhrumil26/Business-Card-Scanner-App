import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/subscription/models/subscription_models.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';

void main() {
  group('Subscription & Feature CRUD Sync', () {
    SubscriptionPlanModel makeFreePlan({List<String> features = const []}) {
      return SubscriptionPlanModel(
        id: 'plan-free',
        name: 'Free',
        description: 'Free tier',
        monthlyPrice: 0,
        annualPrice: 0,
        features: features,
        limits: {'monthly_scans': 15, 'batch_limit': 1},
      );
    }

    SubscriptionPlanModel makeStarterPlan({
      List<String> features = const [
        SubscriptionProvider.featureBatchScanning,
        SubscriptionProvider.featureExpoFinder,
      ],
      int monthlyScans = 100,
      int batchLimit = 10,
    }) {
      return SubscriptionPlanModel(
        id: 'plan-starter',
        name: 'Starter',
        description: 'Starter tier',
        monthlyPrice: 50,
        annualPrice: 499,
        features: features,
        limits: {'monthly_scans': monthlyScans, 'batch_limit': batchLimit},
      );
    }

    test('Free user sees Free limits and 0 paid features by default', () {
      final provider = SubscriptionProvider();
      provider.setTestState(
        plans: [makeFreePlan(), makeStarterPlan()],
        subscription: null,
        entitlements: const [],
      );

      expect(provider.hasActivePremium, isFalse);
      expect(provider.monthlyScanLimit, 15);
      expect(provider.batchScanLimit, 1);
      expect(provider.activeFeatureKeys, isEmpty);
      expect(provider.hasFeature(SubscriptionProvider.featureBatchScanning), isFalse);
      expect(provider.hasFeature(SubscriptionProvider.featureExpoFinder), isFalse);
    });

    test('Admin adding a feature to Starter immediately unlocks it in app', () {
      final provider = SubscriptionProvider();
      final activeSub = UserSubscriptionModel(
        id: 'sub-1',
        planId: 'plan-starter',
        planName: 'Starter',
        billingCycle: 'monthly',
        amountPaid: 50,
        status: 'active',
      );

      // Initially Starter has batch_scanning + expo_finder_access
      provider.setTestState(
        plans: [makeFreePlan(), makeStarterPlan()],
        subscription: activeSub,
        entitlements: const [],
      );

      expect(provider.hasActivePremium, isTrue);
      expect(provider.hasFeature(SubscriptionProvider.featureExcelExport), isFalse);

      // Admin adds advanced_excel_export to Starter
      provider.setTestState(
        plans: [
          makeFreePlan(),
          makeStarterPlan(
            features: const [
              SubscriptionProvider.featureBatchScanning,
              SubscriptionProvider.featureExpoFinder,
              SubscriptionProvider.featureExcelExport,
            ],
          ),
        ],
        subscription: activeSub,
        entitlements: const [],
      );

      expect(provider.hasFeature(SubscriptionProvider.featureExcelExport), isTrue);
      expect(
        provider.activeFeatureKeys,
        contains(SubscriptionProvider.featureExcelExport),
      );
    });

    test('Admin removing a feature from Starter immediately locks it in app', () {
      final provider = SubscriptionProvider();
      final activeSub = UserSubscriptionModel(
        id: 'sub-1',
        planId: 'plan-starter',
        planName: 'Starter',
        billingCycle: 'monthly',
        amountPaid: 50,
        status: 'active',
      );

      // Admin removes expo_finder_access from Starter
      provider.setTestState(
        plans: [
          makeFreePlan(),
          makeStarterPlan(
            features: const [SubscriptionProvider.featureBatchScanning],
            monthlyScans: 150,
            batchLimit: 12,
          ),
        ],
        subscription: activeSub,
        entitlements: [
          // Even if stale entitlement existed, plan features govern
          UserEntitlementModel(
            featureKey: SubscriptionProvider.featureExpoFinder,
            isEnabled: true,
          ),
        ],
      );

      expect(provider.hasFeature(SubscriptionProvider.featureBatchScanning), isTrue);
      expect(provider.hasFeature(SubscriptionProvider.featureExpoFinder), isFalse);
      expect(provider.monthlyScanLimit, 150);
      expect(provider.batchScanLimit, 12);
    });

    test('Stale removed keys and logout clear() are handled safely', () {
      final provider = SubscriptionProvider();
      provider.setTestState(
        plans: [makeFreePlan()],
        subscription: null,
        entitlements: [
          UserEntitlementModel(featureKey: 'advanced_ai_extraction', isEnabled: true),
          UserEntitlementModel(featureKey: 'dashboard_customization', isEnabled: true),
          UserEntitlementModel(featureKey: 'advanced_contact_filters', isEnabled: true),
        ],
      );

      expect(provider.entitlements, isEmpty);
      expect(provider.activeFeatureKeys, isEmpty);

      provider.clear();
      expect(provider.hasLoaded, isFalse);
      expect(provider.hasActivePremium, isFalse);
      expect(provider.hasFeature(SubscriptionProvider.featureBatchScanning), isFalse);
    });
  });
}

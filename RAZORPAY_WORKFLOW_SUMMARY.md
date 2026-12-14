# ScanX — Razorpay Integration Workflow Summary

This document maps the exact end-to-end **Razorpay Subscription & Feature Lock/Unlock** workflow implemented across the **Admin Web Panel**, **Supabase Edge Functions & Database**, and **Flutter App**.

---

## 1. End-to-End Workflow Diagram

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Admin (Web Panel)
    actor User as User (Flutter Mobile/Web)
    participant DB as Supabase PostgreSQL
    participant EF as Edge Functions
    participant RZP as Razorpay API / Checkout

    Admin->>DB: Create/Edit Plan (Free ₹0, Starter ₹50, ScanX Pro ₹100)
    User->>EF: Invoke get-my-subscription
    EF->>DB: Read subscriptions + user_entitlements + Free plan fallback
    EF-->>User: Return active plan, entitlements & payment history

    User->>EF: Invoke create-payment-order (planId, billingCycle)
    EF->>DB: Validate active plan & compute INR amount (paise)
    EF->>RZP: POST /v1/orders (amount, currency: INR)
    RZP-->>EF: Return razorpay_order_id
    EF->>DB: Insert payments row (status: created)
    EF-->>User: Return orderId, keyId, amount, prefill

    User->>RZP: Open Razorpay Checkout (Mobile SDK / Web checkout.js)
    RZP-->>User: Payment Success (paymentId, orderId, signature)

    User->>EF: Invoke verify-payment (orderId, paymentId, signature)
    EF->>EF: Verify HMAC-SHA256 signature
    EF->>RZP: GET /v1/payments/{paymentId} (verify captured/authorized)
    EF->>DB: activateVerifiedPayment() -> subscriptions + payments + user_entitlements + audit_logs
    EF-->>User: Return success + expiryDate

    RZP-->>EF: Async Webhook (payment.captured / payment.failed)
    EF->>EF: Verify X-Razorpay-Signature
    EF->>DB: Idempotent update (subscription_events + activate/fail)

    User->>EF: Refresh fetchMySubscription()
    EF-->>User: Updated plan & unlocked features
```

---

## 2. Step-by-Step Workflow Breakdown

### Step 1 — Admin Plan & Feature Management (`web/`)
- **Screens**:
  - `web/src/modules/subscriptions/pages/PremiumPlansPage.tsx`
  - `web/src/modules/subscriptions/pages/PremiumFeaturesPage.tsx`
  - `web/src/modules/subscriptions/pages/CustomerSubscriptionsPage.tsx`
  - `web/src/modules/subscriptions/pages/PaymentHistoryPage.tsx`
- **Database**: `supabase/migrations/006_subscriptions_razorpay.sql` & `supabase/migrations/016_three_tier_plans.sql` (`subscription_plans`, `subscriptions`, `payments`, `user_entitlements`, `subscription_events`, `billing_audit_logs`).
- **Behavior**:
  - Admin creates/edits/deactivates/deletes plans (`Free ₹0`, `Starter ₹50`, `ScanX Pro ₹100`).
  - Existing subscribers retain their original `amount_paid` and `expiry_date` if prices change.
  - Checking *"Apply feature & limit changes to existing active subscribers immediately"* calls `admin-manage-subscriptions` (`apply_plan_features_to_subscribers`) to sync `user_entitlements`.

### Step 2 — Order Creation (`create-payment-order`)
- **File**: `supabase/functions/create-payment-order/index.ts`
- **Secrets Used**: `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`
- **Flow**:
  1. Authenticates user JWT.
  2. Reads selected plan from `subscription_plans` and calculates server-side amount (`monthly_price` or `annual_price` × 100 paise).
  3. Calls Razorpay Orders API (`https://api.razorpay.com/v1/orders`).
  4. Inserts a `payments` row (`status: 'created'`) and returns `orderId`, `keyId`, `amount`, and `prefill`.

### Step 3 — Flutter Checkout (`PremiumPlansScreen`)
- **Files**:
  - `frontend/lib/features/subscription/screens/premium_plans_screen.dart`
  - `frontend/lib/features/subscription/screens/razorpay_web_impl.dart`
  - `frontend/lib/features/subscription/screens/razorpay_web_stub.dart`
- **Flow**:
  - `Free (₹0)` plan is shown as `"Current Plan (Free)"` (never calls Razorpay).
  - Paid plans (`Starter ₹50`, `ScanX Pro ₹100`) call `create-payment-order`, then launch `razorpay_flutter` on Android/iOS or Razorpay `checkout.js` on Web.

### Step 4 — Payment Verification & Activation (`verify-payment`)
- **Files**: `supabase/functions/verify-payment/index.ts` & `supabase/functions/_shared/billing.ts`
- **Flow**:
  1. Verifies HMAC-SHA256 signature (`orderId|paymentId` with `RAZORPAY_KEY_SECRET`).
  2. Fetches the payment from Razorpay (`GET /v1/payments/{paymentId}`) to confirm amount, currency (`INR`), order ID, and status (`captured` or `authorized`).
  3. Calls `activateVerifiedPayment()`:
     - Marks previous active subscriptions as `cancelled`.
     - Inserts active row into `subscriptions` with calendar-accurate UTC expiry (`add_billing_period_utc`).
     - Updates `payments` (`status: 'paid'`).
     - Calls `syncUserEntitlements()` to populate `user_entitlements` (using `batch_limit` for `batch_scanning` and `monthly_scans` for other keys).
     - Writes an entry to `billing_audit_logs`.

### Step 5 — Async Webhook Backup (`razorpay-webhook`)
- **File**: `supabase/functions/razorpay-webhook/index.ts`
- **Secret Used**: `RAZORPAY_WEBHOOK_SECRET`
- **Flow**:
  - Verifies `X-Razorpay-Signature` header.
  - Deduplicates events in `subscription_events` by `razorpay_event_id`.
  - Handles `payment.captured` / `order.paid` (idempotent activation if app closed before `verify-payment`) and `payment.failed`.

### Step 6 — App Entitlement Sync & Feature Enforcement (`SubscriptionProvider`)
- **Files**:
  - `frontend/lib/features/subscription/providers/subscription_provider.dart`
  - `supabase/functions/get-my-subscription/index.ts`
  - `frontend/lib/shared/widgets/feature_lock_dialog.dart`
- **Enforced Features**:
  - `batch_scanning` → **Batch Cards** in Quick Scan (`main_navigation_screen.dart`)
  - `advanced_excel_export` → **`.xlsx` Export** in Contacts (`contact_list_screen.dart`)
  - `expo_finder_access` → **Live Business Expo Detail** (`expo_finder_screen.dart`, `expo_details_screen.dart`)
  - `expo_reminders_save` → **Save, Remind & Calendar** on Expos
  - *(Note: `premium_analytics` and `monthly_scans` quota blocking are currently metadata/display-only without a UI lock.)*

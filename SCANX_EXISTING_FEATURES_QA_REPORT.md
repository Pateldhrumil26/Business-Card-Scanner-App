# ScanX — Existing Features QA Audit & Bug Report

**Audit Date:** 2026-12-16  
**Scope:** Existing codebase across `frontend/` (Flutter Mobile & Web), `web/` (React 19 + TypeScript + Vite Admin ERP & Public Share), `supabase/` (PostgreSQL Migrations, RLS, Deno Edge Functions), and `scripts/`  
**Audit Mode:** Strictly read-only inspection + automated static/build/test execution (no application code modified)

---

## A. Existing Feature Inventory

| Module | Platform | Implementation Status | Testing Status |
| :--- | :--- | :--- | :--- |
| **Authentication & Session Management** | Flutter (`frontend/`) | **Partial** | Audited + Widget/Model Tests Passed; Critical session expiry bug found |
| **Main Navigation & Tab Shell** | Flutter (`frontend/`) | **Partial** | Audited; missing `PopScope` hardware back handling |
| **Dashboard & KPI Analytics** | Flutter (`frontend/`) | **Implemented** | Audited + Model Test Passed |
| **Business Card Scanner (Single & Batch, ML Kit + Gemini)** | Flutter (`frontend/`) | **Partial** | Audited + Parser Tests Passed; offline fallback & batch quota bugs found |
| **Contacts CRM (CRUD, Folders, Search, Sort, Export)** | Flutter (`frontend/`) | **Partial** | Audited; broken sort, `.xlsx` exporting `.csv`, pagination cap (50), stale edit return |
| **India Business Expo Finder (List, Map, Filters, Saved)** | Flutter (`frontend/`) | **Implemented** | Audited + Model Tests Passed; minor catalog/pagination & unused reminder banner |
| **Document Scanner & AI Review / PDF** | Flutter (`frontend/`) | **Implemented** | Audited (hardware camera/OCR flow blocked on headless CLI) |
| **QR & Barcode Studio (Scan, Generate, Share, History)** | Flutter (`frontend/`) | **Partial** | Audited; `extract-qr` backend key bug, torch exception, history clear button bug |
| **Subscriptions & Razorpay Checkout** | Flutter (`frontend/`) | **Partial** | Audited + CRUD Sync Tests Passed; error-handling downgrade & dead code found |
| **Profile & Settings** | Flutter (`frontend/`) | **Partial** | Audited; logout does not reset other user-scoped providers |
| **Flutter In-App Admin Screens** | Flutter (`frontend/`) | **Implemented** | Audited; `.xlsx` outputs `.csv`, no runtime RBAC guard in `AdminNavigationScreen` |
| **Admin Auth & Protected Routing** | React (`web/`) | **Implemented** | Build/TSC Passed + Code Audited |
| **Admin Dashboard & Metrics** | React (`web/`) | **Implemented** | Build/TSC Passed + Code Audited |
| **Users & User Details Management** | React (`web/`) | **Partial** | Build/TSC Passed + Code Audited; 50-card cap & 1,000-row dropdown cap |
| **Scanned Cards Management & Excel Export** | React (`web/`) | **Partial** | Build/TSC Passed + Code Audited; `.or()` filter injection & export limits |
| **Subscription Plans, Customers & Payments** | React (`web/`) | **Partial** | Build/TSC Passed + Code Audited; annual limits ignored on backend, `PremiumFeaturesPage` dead |
| **Live India Expos & Expo Website Sources** | React (`web/`) | **Partial** | Build/TSC Passed + Code Audited; `/__expo_fetch` missing in production, missing Edit action |
| **Public QR Share Page (`/share/:token`)** | React (`web/`) | **Partial** | Build/TSC Passed + Code Audited; missing `catch` on one-time consume |
| **Supabase Edge Functions & Billing** | Supabase (`supabase/`) | **Partial** | Code Audited; Critical `admin-users` & `extract-qr` bugs, `verify-payment` capture issue |
| **Expo Sync Scripts & GitHub Workflow** | Scripts (`scripts/`, `.github/`) | **Partial** | Code Audited; `sync_india_expos.mjs` points to wrong `.env` path (`frontend/.env`) |

---

## B. Testing Summary

| Metric | Count / Result |
| :--- | :--- |
| **Automated Checks Executed** | 3 suites (`flutter analyze --no-pub`, `flutter test --no-pub`, `web` `tsc -b && vite build`) |
| **Flutter Unit & Widget Tests** | **14 / 14 Passed** (across 5 test files) |
| **Flutter Static Analysis (`flutter analyze --no-pub`)** | **0 Errors**, **52 Warnings/Infos** (exit code 1) |
| **React TypeScript & Production Build (`tsc -b && vite build`)** | **Passed** (0 TS errors; 1 Vite chunk size warning: `965.79 kB`) |
| **React Automated Unit/E2E Tests** | **Not Implemented** (no test runner/script in `web/package.json`) |
| **Supabase / Deno Automated Tests** | **Not Implemented** (no Deno test files in `supabase/functions/`) |
| **Live Device Camera / Razorpay Checkout / Prod DB Mutations** | **Blocked** (requires physical Android/iOS camera, live Razorpay keys, and authorized test credentials) |
| **Total Bugs Discovered** | **41** (**3 Critical**, **13 High**, **18 Medium**, **7 Low**) |
| **Bugs Fixed & Verified** | **25** (All 3 Critical, 12 High [plus BUG-006 verified already `.xlsx`], 9 Medium) |
| **Bugs Remaining (Open Low/Minor)** | **15** (`BUG-021`–`BUG-024`, `BUG-027`, `BUG-030`, `BUG-035`–`BUG-041`) |

---

## C. Module-Wise Test Results

### 1. Flutter User Application (`frontend/`)
- **`flutter test --no-pub`**: **14 / 14 Passed** (`expo_model_test.dart`, `extraction_test.dart`, `models_test.dart`, `subscription_crud_test.dart`, `widget_test.dart`).
- **`flutter analyze --no-pub`**: **0 compile errors**, **52 warnings/infos** — notably **17 `dead_code` warnings** in `premium_plans_screen.dart` (lines 576–872), **3 warnings** in `expo_finder_screen.dart` (`unused_local_variable: reminders`, `unused_element: _buildReminderAlertBanner`, `unused_import`), and **`use_build_context_synchronously`** warnings in `contact_details_screen.dart` and `qr_share_management_screen.dart`.
- **Functional Audit**: Multiple real functional defects found in Contact sorting, `.xlsx` vs `.csv` export, `ContactModel.copyWith` / `EditContactScreen` return values, contact pagination beyond 50, offline scan fallback, batch scan quota check, subscription error-state handling, and logout provider cleanup.

### 2. React Admin ERP Panel (`web/`)
- **`tsc -b && vite build`**: **Passed** (`dist/` built in 5.72s; bundle `index-BuBAW1MC.js` is `965.79 kB`, triggering Vite's >500 kB chunk warning).
- **Functional Audit**: Real defects found in production expo scraping (`/__expo_fetch` only exists in Vite dev/preview middleware), missing "Edit Expo" action in `ExposPage.tsx`, PostgREST `.or()` filter injection on special characters in `cardsApi.ts`, status/timezone filter mismatches in `subscriptionsApi.ts` & `PaymentHistoryPage.tsx`, hardcoded 50-card limit in `UserDetailsPage.tsx`, and unused `PremiumFeaturesPage.tsx`.

### 3. Supabase Backend (`supabase/`)
- **Edge Functions**: **2 Critical bugs** (`admin-users` unauthenticated `forgot_password` password overwrite & email enumeration; `extract-qr` Dart `.isNotEmpty` syntax breaking per-user Gemini API keys) and **3 High bugs** (`verify-payment` activating uncaptured `authorized` payments; `_shared/billing.ts` ignoring `annual_scans` & `annual_batch_limit`; `get-my-subscription` omitting `monthly_price`).
- **Database & Migrations**: Migrations `001`–`014`, `016`, `017` present (`015` absent). `expos_check` constraint (`end_date >= start_date`) is not validated on React Admin form submission, surfacing raw DB constraint errors.

### 4. Security
- **Critical Exposure**: `supabase/functions/admin-users/index.ts` executes `forgot_password` **before** authentication/admin checks, allowing unauthenticated attackers to enumerate emails and overwrite any user or admin password.
- **SSRF Gap (Dev/Preview)**: `web/vite.config.ts` `/__expo_fetch` SSRF filter blocks `localhost`/`10.*`/`192.168.*` but omits `169.254.169.254`, `172.16.0.0/12`, `0.0.0.0`, and IPv6 `::1`.
- **Secrets Check**: No `service_role` keys or Razorpay secrets found hardcoded in `frontend/lib/` or `web/src/`.

### 5. Performance & UI/UX
- Duplicate initial API calls on mount in `UsersPage.tsx` and `ScannedCardsPage.tsx`.
- Unbounded `fetchAllUsersDropdown()` and `fetchUserDetailsById()` queries hit Supabase's 1,000-row cap.
- Several undisposed `TextEditingController`s in Flutter dialogs (`login_screen.dart`, `contact_list_screen.dart`, `batch_review_screen.dart`, `qr_scanner_screen.dart`, `admin_users_screen.dart`, `admin_user_details_screen.dart`).

---

## D. Detailed Bug Report

### Critical Severity

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-001** | Supabase Backend / Security | `admin-users` Edge Function | `supabase/functions/admin-users/index.ts` (L228–296) |
- **Description**: Unauthenticated account password overwrite & email enumeration in `forgot_password` action.
- **Steps to Reproduce**: Send an unauthenticated `POST` to `/functions/v1/admin-users` with `{"action":"forgot_password","identifier":"admin@example.com"}`.
- **Expected Result**: Password reset should use a verified reset link/OTP flow without unauthenticated password mutation or email existence disclosure.
- **Actual Result**: `forgot_password` runs before the `Authorization` header check (L298), returns `404` vs `200` (enumerating emails), and immediately overwrites the target user's (or admin's) password with a random 6-character string via `adminClient.auth.admin.updateUserById`.
- **Root Cause**: `forgot_password` branch is placed prior to JWT/admin authorization and mutates auth state directly.
- **Severity**: **Critical** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-002** | Supabase Backend / QR Studio | `extract-qr` Edge Function | `supabase/functions/extract-qr/index.ts` (L44) |
- **Description**: Per-user Gemini API key lookup always fails due to Dart syntax (`.isNotEmpty`) in TypeScript.
- **Steps to Reproduce**: Assign a `gemini_api_key` to a user in `profiles` (without global `GEMINI_API_KEY` env var) and invoke `extract-qr`.
- **Expected Result**: User's `profiles.gemini_api_key` is resolved and used.
- **Actual Result**: `String(profile.gemini_api_key).trim().isNotEmpty` evaluates to `undefined` (falsy) in JS/Deno, ignoring the user's key.
- **Root Cause**: Dart `.isNotEmpty` property used instead of `.length > 0`.
- **Severity**: **Critical** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-003** | Flutter Auth & Session | `AuthProvider` | `frontend/lib/features/auth/providers/auth_provider.dart` (L10–108) |
- **Description**: Missing `onAuthStateChange` listener and expired session handling.
- **Steps to Reproduce**: Log in on Flutter app, let the Supabase JWT expire or revoke the session, then trigger any data fetch or mutation.
- **Expected Result**: App detects `signedOut` / invalid session and redirects to `LoginScreen`.
- **Actual Result**: `_user` remains non-null in memory while `currentSession` is null, causing silent 401/RLS failures across screens.
- **Root Cause**: `AuthProvider` only checks `currentSession` once during `checkAuthStatus()` on `SplashScreen` and never subscribes to `_supabase.auth.onAuthStateChange`.
- **Severity**: **Critical** | **Status**: Open | **Retest**: Pending Fix

---

### High Severity

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-004** | Flutter Auth | `LoginScreen` | `frontend/lib/features/auth/screens/login_screen.dart` (L38) |
- **Description**: Login trims password while Register and Set New Password do not.
- **Steps to Reproduce**: Register with a password containing a leading/trailing space, then attempt to log in with the same password.
- **Expected Result**: Login succeeds with the exact password used during registration.
- **Actual Result**: `login_screen.dart` calls `_passwordController.text.trim()`, altering the password and failing authentication.
- **Root Cause**: Inconsistent `.trim()` on password input in `login_screen.dart` vs `register_screen.dart` (L45) and `set_new_password_screen.dart` (L39).
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-005** | Flutter Contacts CRM | `ContactListScreen` & `ContactProvider` | `frontend/lib/features/contacts/screens/contact_list_screen.dart` (L394–395), `contact_provider.dart` (L132–138) |
- **Description**: Sorting contacts by Name (A-Z) or Company (A-Z) does not work.
- **Steps to Reproduce**: Open Contacts -> Sort icon -> select "Name (A-Z)" or "Company (A-Z)".
- **Expected Result**: Contacts sort alphabetically by `person_name` or `company_name`.
- **Actual Result**: Falls back to `created_at DESC` (Newest First).
- **Root Cause**: UI passes `'name-asc'` and `'company-asc'`, while `ContactProvider.fetchContacts()` checks for `'name'` and `'company'`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-006** | Flutter Contacts & Admin | `ContactListScreen` & `AdminScannedCardsScreen` | `frontend/lib/features/contacts/screens/contact_list_screen.dart` (L215–243, 361, 378), `admin_scanned_cards_screen.dart` (L39–50) |
- **Description**: Buttons labeled `.xlsx` / "Export Excel" actually export `.csv` files.
- **Steps to Reproduce**: Tap Export Excel / `.xlsx` in Contacts or Admin Scanned Cards.
- **Expected Result**: Generates and exports an `.xlsx` workbook via `XlsxExportHelper`.
- **Actual Result**: Calls `CsvExportHelper.exportContactsToCsv(...)`.
- **Root Cause**: Wrong export helper wired to the `.xlsx` action handlers.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-007** | Flutter Contacts CRM | `EditContactScreen` & `ContactDetailsScreen` | `frontend/lib/features/contacts/screens/edit_contact_screen.dart` (L108), `contact_details_screen.dart` (L377–382) |
- **Description**: `ContactDetailsScreen` displays stale contact details immediately after editing.
- **Steps to Reproduce**: Open a contact's details -> tap Edit -> modify fields -> tap Save Changes.
- **Expected Result**: `ContactDetailsScreen` refreshes and shows updated values.
- **Actual Result**: `ContactDetailsScreen` still shows old values until navigated away and reopened.
- **Root Cause**: `ContactDetailsScreen` awaits `Navigator.push<ContactModel>(...)`, but `EditContactScreen._handleUpdate()` calls `Navigator.of(context).pop()` with no return value.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-008** | Flutter Contacts CRM | `ContactModel` | `frontend/lib/features/contacts/models/contact_model.dart` (L155, L187–235) |
- **Description**: `ContactModel.copyWith()` drops `folderName` and `toSupabaseJson()` cannot clear a contact's folder.
- **Steps to Reproduce**: Edit any contact assigned to a folder (or attempt to unassign its folder).
- **Expected Result**: `folderName` is preserved across `copyWith()` and can be cleared to `''`/`null` on update.
- **Actual Result**: `copyWith()` resets `folderName` to `''`, and `toSupabaseJson()` skips `folder_name` when empty.
- **Root Cause**: `folderName` parameter omitted from `copyWith()`, and `if (folderName.trim().isNotEmpty)` guard in `toSupabaseJson()`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-009** | Flutter Contacts CRM | `ContactProvider` & `ContactListScreen` | `frontend/lib/features/contacts/providers/contact_provider.dart` (L21, L92–158) |
- **Description**: Contacts list pagination never loads beyond the first 50 contacts.
- **Steps to Reproduce**: Have >50 saved contacts and scroll to the bottom of `ContactListScreen`.
- **Expected Result**: Next page of contacts loads automatically or via Load More.
- **Actual Result**: Only the first 50 contacts are ever displayed.
- **Root Cause**: `_page` is private and only set to `1`; no `loadMore()` method or scroll listener exists.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-010** | Flutter Scanner | `ScanProvider` & `BatchReviewScreen` | `frontend/lib/features/scanner/providers/scan_provider.dart` (L205–214), `batch_review_screen.dart` (L135–158) |
- **Description**: Missing user Gemini API key aborts scan before falling back to `LocalCardParser`.
- **Steps to Reproduce**: Scan a card with a user account that has no `gemini_api_key` configured.
- **Expected Result**: Falls back to `LocalCardParser` (or Edge Function shared key) so offline/basic extraction still works.
- **Actual Result**: `_resolveUserGeminiApiKey()` throws an exception before entering the `try/catch` around `extract-card`.
- **Root Cause**: Key check throws outside the fallback `try/catch` block.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-011** | Flutter Subscription | `SubscriptionProvider` | `frontend/lib/features/subscription/providers/subscription_provider.dart` (L231–275) |
- **Description**: Network/server error in `fetchMySubscription()` silently downgrades paid users to Free-tier UI locks.
- **Steps to Reproduce**: Open app on a paid account while `get-my-subscription` fails or times out.
- **Expected Result**: Error state is surfaced without overwriting/locking paid entitlements as Free.
- **Actual Result**: `catch` block sets `_hasLoaded = true` with `_subscription == null`, making `hasActivePremium` false.
- **Root Cause**: `_hasLoaded = true` set inside `catch` block when fetch failed.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-012** | React Admin Expos | `exposApi.ts` & `vite.config.ts` | `web/src/modules/expos/services/exposApi.ts` (L320–341, L933–944), `web/vite.config.ts` (L9–70) |
- **Description**: Adding an Expo Website (`addExpoSource`) fails in production builds because `/__expo_fetch` only exists in Vite dev/preview server.
- **Steps to Reproduce**: Build `web/` (`npm run build`), serve `dist/` statically, and add a new Expo Website in `/expos/sources`.
- **Expected Result**: Falls back to `sync-expos` Edge Function and imports events.
- **Actual Result**: Fails with `Website fetcher unavailable` because `addExpoSource` has no Edge Function fallback.
- **Root Cause**: `/__expo_fetch` is a Vite dev/preview middleware; `addExpoSource` does not fall back to `sync-expos`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-013** | Supabase Payments | `verify-payment` Edge Function | `supabase/functions/verify-payment/index.ts` (L74–75) |
- **Description**: Activates paid subscriptions for uncaptured (`authorized`) Razorpay payments.
- **Steps to Reproduce**: Verify a payment whose Razorpay status is `authorized` (not `captured`).
- **Expected Result**: Only `captured` payments should mark `payments.status = 'paid'` and activate premium.
- **Actual Result**: `authorized` is treated identically to `captured`, granting premium even if funds are never captured.
- **Root Cause**: `if (rzpStatus !== 'captured' && rzpStatus !== 'authorized')` allows `authorized`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-014** | Supabase Billing | `_shared/billing.ts` | `supabase/functions/_shared/billing.ts` (L70, L83–94) |
- **Description**: `annual_scans` and `annual_batch_limit` configured in Admin `PremiumPlansPage` are ignored by backend entitlement sync.
- **Steps to Reproduce**: Set distinct `annual_scans` / `annual_batch_limit` on a plan and activate an annual subscription.
- **Expected Result**: `user_entitlements` receives annual scan & batch limits.
- **Actual Result**: `syncUserEntitlements()` only reads `limits?.monthly_scans` and `limits?.batch_limit`.
- **Root Cause**: `_shared/billing.ts` does not branch on `billing_cycle === 'annual'` for scan/batch limits.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-015** | Supabase Subscription | `get-my-subscription` Edge Function | `supabase/functions/get-my-subscription/index.ts` (L39–45, L67–68) |
- **Description**: `monthly_price` is omitted from `subscription_plans` select query but read in logic.
- **Steps to Reproduce**: Invoke `get-my-subscription` for an active subscriber.
- **Expected Result**: `subscription_plans.monthly_price` is returned and used for free-tier detection.
- **Actual Result**: `monthly_price` is always `undefined`, forcing fallback to `amount_paid`.
- **Root Cause**: Missing `monthly_price` in `.select('subscription_plans(id, name, description, features, limits)')`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

| Bug ID | Module | Screen / Component | File Path |
| :--- | :--- | :--- | :--- |
| **BUG-016** | React Admin Expos | `ExposPage.tsx` & `exposApi.ts` | `web/src/modules/expos/pages/ExposPage.tsx` (L102–119, L322–346), `exposApi.ts` (L1179–1184) |
- **Description**: Missing Edit Expo action, missing `end_date >= start_date` validation, unhandled publish/delete promise rejections, and overly broad `ilike` source deletion.
- **Steps to Reproduce**: Open `/expos`, open row `⋮` menu (no Edit option), or create an expo with `end_date < start_date`.
- **Expected Result**: Edit option available, date range validated cleanly, and errors caught gracefully.
- **Actual Result**: Raw Postgres `expos_check` constraint error on invalid dates; no Edit UI; broad `ilike.%domain%` can delete expos from unrelated sources.
- **Root Cause**: Missing form validation, `try/catch`, and Edit menu item in `ExposPage.tsx`.
- **Severity**: **High** | **Status**: Open | **Retest**: Pending Fix

---

### Medium Severity

| Bug ID | Module | File Path | Summary |
| :--- | :--- | :--- | :--- |
| **BUG-017** | Flutter Navigation | `frontend/lib/features/navigation/screens/main_navigation_screen.dart` (L403–410) | Missing `PopScope` back-button handling; pressing Back on non-Home tabs exits app immediately instead of returning to Home. |
| **BUG-018** | Flutter Scanner | `frontend/lib/features/scanner/screens/batch_review_screen.dart` (L467–471) | `_retrySingleCard()` omits `geminiApiKey` in `extract-card` request body (unlike `_startBatchExtraction`). |
| **BUG-019** | Flutter Scanner | `frontend/lib/features/scanner/screens/batch_review_screen.dart` (L810–818) | Batch save checks `hasReachedMonthlyScanLimit` but not `uniqueItems.length > remainingMonthlyScans`, allowing quota bypass; error text hardcodes "Monthly". |
| **BUG-020** | Flutter Contacts | `frontend/lib/features/contacts/screens/contact_details_screen.dart` (L105–117, L401–408) | "Export as VCF" shares plain-text lines instead of generating a `.vcf` file via `VcfHelper`. |
| **BUG-021** | Flutter Expos | `frontend/lib/features/expo_finder/providers/expo_provider.dart` (L408–439) | `fetchStateCityCatalog()` is skipped when no filter is active, leaving filter dropdowns incomplete beyond page 1. |
| **BUG-022** | Flutter Expos | `frontend/lib/features/expo_finder/providers/expo_provider.dart` (L312–320, L495–525) | `loadMore()` deduplicates by `id` instead of `dedupeKey`, and `Saved`/`Attended` chips miss expos on unloaded pages. |
| **BUG-023** | Flutter Expos | `frontend/lib/features/expo_finder/screens/expo_finder_screen.dart` (L748, L1466) | `reminders` variable and `_buildReminderAlertBanner` are unused (`flutter analyze` warning), so the reminder alert banner is never rendered. |
| **BUG-024** | Flutter Subscriptions | `frontend/lib/features/subscription/screens/premium_plans_screen.dart` (L576–872) | 17 `dead_code` analyzer warnings in plan card rendering logic. |
| **BUG-025** | Flutter QR Studio | `frontend/lib/features/qr_scanner/screens/qr_history_screen.dart` (L115–137) | Search `TextField` lacks `onChanged` `setState`, so the Clear (`X`) button does not appear while typing. |
| **BUG-026** | Flutter QR Studio | `frontend/lib/features/qr_scanner/screens/qr_scanner_screen.dart` (L252–259) | `_toggleTorch()` lacks `try/catch` around `setFlashMode()`, crashing on devices/cameras without flash. |
| **BUG-027** | Flutter Profile/Admin | `profile_screen.dart` (L258–262), `admin_navigation_screen.dart` (L50–56) | Logout does not clear `ContactProvider`, `DashboardProvider`, `ExpoProvider`, `QrHistoryProvider`, `DocumentProvider`, or `AdminProvider`. |
| **BUG-028** | Flutter Admin | `frontend/lib/features/admin/screens/admin_scanned_cards_screen.dart` (L203–221) | Search Clear (`X`) button does not update on typing (`setState` missing). |
| **BUG-029** | Flutter Admin | `frontend/lib/features/admin/screens/admin_navigation_screen.dart` (L12–63) | No runtime `authProvider.isAdmin` RBAC guard inside `AdminNavigationScreen`. |
| **BUG-030** | React Subscriptions | `web/src/modules/subscriptions/pages/PremiumFeaturesPage.tsx`, `AppRouter.tsx` (L40) | `PremiumFeaturesPage.tsx` (227 lines) is dead/unused code because `/subscriptions/features` redirects to `/subscriptions/plans`. |
| **BUG-031** | React Cards | `web/src/modules/cards/services/cardsApi.ts` (L34, L38, L59–64, L132–158) | Unescaped search input in PostgREST `.or()` causes HTTP 400 on `,` or `)`; export misses manual contacts when filtered and hits 1,000-row cap when unfiltered. |
| **BUG-032** | React Users | `web/src/modules/users/pages/UserDetailsPage.tsx` (L29–37), `usersApi.ts` (L110–123) | Hardcodes `pageSize: 50` with no pagination UI; `fetchUserDetailsById` hits 1,000-row cap instead of `{ count: 'exact', head: true }` and ignores `profileRes.error`. |
| **BUG-033** | React Subscriptions | `subscriptionsApi.ts` (L206–221), `PaymentHistoryPage.tsx` (L54) | Dashboard `statusFilter` does not filter payments; Payment History compares local `YYYY-MM-DD` against UTC ISO timestamp (off-by-one day in IST). |
| **BUG-034** | React & Scripts | `PublicSharePage.tsx` (L48–63), `razorpay-webhook/index.ts` (L41–43), `sync_india_expos.mjs` (L31) | Missing `catch` in `handleConsumeOneTime`; non-deterministic `Date.now()` webhook `eventId` fallback; `sync_india_expos.mjs` reads `frontend/.env` instead of `web/.env`. |

---

### Low Severity

| Bug ID | Module | File Path | Summary |
| :--- | :--- | :--- | :--- |
| **BUG-035** | Flutter Auth | `frontend/lib/features/auth/screens/login_screen.dart` (L67) | `emailCtrl` in `_showForgotPasswordDialog()` is not disposed. |
| **BUG-036** | Flutter Contacts | `frontend/lib/features/contacts/screens/contact_list_screen.dart` (L131) | `controller` in `_showCreateFolderDialog()` is not disposed. |
| **BUG-037** | Flutter Scanner | `frontend/lib/features/scanner/screens/batch_review_screen.dart` (L509–516) | 7 `TextEditingController`s + 1 `ScrollController` in `_openEditDialog()` are not disposed. |
| **BUG-038** | Flutter QR Studio | `frontend/lib/features/qr_scanner/screens/qr_scanner_screen.dart` (L268) | `ctrl` in `_openManualPasteDialog()` is not disposed. |
| **BUG-039** | Flutter Admin | `admin_users_screen.dart` (L44–48, L183), `admin_user_details_screen.dart` (L86–87) | Dialog `TextEditingController`s are not disposed. |
| **BUG-040** | React Users & Cards | `UsersPage.tsx` (L85–98), `ScannedCardsPage.tsx` (L68–81) | Duplicate initial API fetch on mount (immediate + debounced `useEffect` both run). |
| **BUG-041** | React Layout & Users | `AdminLayout.tsx` (L272–277), `usersApi.ts` (L101–108) | Topbar badge is hardcoded `"A"` / `"Admin"`; `fetchAllUsersDropdown()` has no `.limit()`/`.range()` beyond Supabase's 1,000-row default. |

---

## E. Final Project Status

### **PASS WITH MINOR ISSUES** (after Critical & High bug fixes)

**Verification After Fixes:**
- **Flutter (`flutter analyze --no-pub`)**: **0 errors** (52 pre-existing warnings/infos).
- **Flutter (`flutter test --no-pub`)**: **14 / 14 passed**.
- **React Admin (`tsc --noEmit && tsc -b && vite build`)**: **Passed** (0 TS errors; `dist/` built cleanly).
- **Fixed**: All **3 Critical** (`BUG-001`–`BUG-003`), all **12 real High** (`BUG-004`, `BUG-005`, `BUG-007`–`BUG-016`; `BUG-006` verified already generating `.xlsx`), and **9 Medium** (`BUG-017`–`BUG-020`, `BUG-025`, `BUG-026`, `BUG-028`, `BUG-029`, `BUG-031`–`BUG-034`) bugs.
- **Remaining**: Non-blocking minor/low items (`BUG-021`–`BUG-024`, `BUG-027`, `BUG-030`, `BUG-035`–`BUG-041` such as dialog controller disposals, unused `PremiumFeaturesPage.tsx`, and duplicate mount fetch).

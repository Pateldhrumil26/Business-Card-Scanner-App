# ScanX — MVP Production & Play Store Readiness Audit Report

*(Audit-only report based on direct inspection of `frontend/`, `web/`, and `supabase/` source code. No code was modified.)*

---

## A. Overall Readiness Verdict

**Verdict: Not Ready (Close to Closed Beta — Blocker Issues for Public Play Store Launch)**

Core scanning, Gemini AI extraction, CRM directory, `.xlsx` export, and the Web/Mobile Admin Panels are implemented and functional, **but** several P0/P1 security, Play Store compliance, and release-build blockers prevent public launch today.

---

## B. Feature Status

| Feature | Status | Notes (From Code Inspection) |
| :--- | :--- | :--- |
| **Login, Forgot Password & First-Login Reset** | **Working** | Email/Login ID sign-in, Gmail SMTP 6-char reset (`admin-users`), forced `SetNewPasswordScreen` on first login. |
| **User Self-Registration** | **Partially Working / Unlinked** | `RegisterScreen` exists in `frontend/lib/screens/auth/register_screen.dart`, but is not linked from `LoginScreen` (accounts are Admin-created). |
| **Single Business Card Scan (Front & Back)** | **Working** | Google ML Kit Document Scanner + OCR + Gemini (`extract-card`) + `ExtractedDetailsScreen`. |
| **Batch Scanning** | **Partially Working** | Multi-card scanning + Gemini extraction (`BatchReviewScreen`) works, **but** batch mode only captures/uploads **front** images (no back-side capture per card in batch). |
| **OCR & Gemini AI Extraction** | **Working** | Uses per-user `gemini_api_key` via `extract-card` Edge Function; blocks scanning with error if key is missing. |
| **Contact Review, Edit & Save** | **Working** | Full edit form, expandable multiline Business Address, Website, Person 2, Notes. |
| **Duplicate Detection (Phone & Email)** | **Working (Client-Side)** | Implemented in `frontend/lib/providers/contact_provider.dart` for Single & Batch scan; **no DB unique constraint** for concurrent requests. |
| **Contacts Directory, Search & Sort** | **Working** | Searchable, sortable (`newest`, `oldest`, `name-asc`, `company-asc`), paginated. |
| **Call & Email Actions** | **Working** | Uses `url_launcher` with `<queries>` (`tel`, `mailto`) in `AndroidManifest.xml`. |
| **Excel (`.xlsx`) Export** | **Working** | Pure-Dart `.xlsx` on Mobile/Web + `MediaStore.Downloads` notification on Android (`MainActivity.kt`) + `xlsx` in Web Admin. |
| **User & Admin Dashboards** | **Working** | User stats (`get_dashboard_stats`) & Admin stats/users/cards (`get_admin_dashboard_stats`, `get_admin_users_summary`). |
| **In-App Account Deletion** | **Broken / Missing** | No self-service account deletion UI or Edge Function exists (mandatory for Google Play). |
| **Offline / Real-World Stress Tests** | **Not Tested** | Not executed on low-memory devices or live unstable networks in this audit. |

---

## C. Critical Issues

### P0: Critical — Must Fix Before Release
1. **Missing In-App & Web Account Deletion (Play Store Rejection)**
   - **Affected:** `frontend/lib/screens/profile/profile_screen.dart`, `supabase/functions/`
   - **Why it matters:** Google Play strictly rejects apps with account creation/login that do not provide an in-app **Delete Account** option and an external deletion request URL.
   - **Recommended fix:** Add a `delete_own_account` Edge Function action (deleting Storage objects in `business-cards/<uid>/`, `contacts`, `business_cards`, `profiles`, and `auth.users`) and a **Delete Account** button in `ProfileScreen`, plus an external deletion page/link.
   - **Estimated effort:** 0.5–1 day.

2. **Public Storage Bucket Exposes All Business Card Images**
   - **Affected:** `supabase/migrations/001_initial_schema.sql`
   - **Why it matters:** `business-cards` bucket is created with `public = true` and `TO public` `SELECT` policy. Anyone with a card image URL can view private customer business cards without authentication.
   - **Recommended fix:** Set `public = false`, restrict storage `SELECT` to `auth.uid()::text = (storage.foldername(name))[1] OR public.is_admin()`, and use signed URLs.
   - **Estimated effort:** 0.5–1 day.

3. **Release APK Signed with Debug Key & Placeholder Application ID**
   - **Affected:** `frontend/android/app/build.gradle.kts`
   - **Why it matters:** `signingConfig = signingConfigs.getByName("debug")` and `applicationId = "com.businesscard.scanner.frontend"` cannot be published to Google Play Store.
   - **Recommended fix:** Set a permanent production `applicationId` (e.g. `com.codnestx.scanx`), create a release keystore (`key.jks` + `key.properties`), and configure release signing + AAB (`flutter build appbundle --release`).
   - **Estimated effort:** 2–4 hours.

4. **Unauthenticated `forgot_password` Has No Rate Limiting / Captcha**
   - **Affected:** `supabase/functions/admin-users/index.ts`
   - **Why it matters:** Anyone can repeatedly call `forgot_password` for any email address, overwriting their password and spamming Gmail SMTP quota.
   - **Recommended fix:** Add per-IP / per-email cooldown rate limiting (or switch to a time-limited reset link/code) before public launch.
   - **Estimated effort:** 0.5 day.

---

### P1: High — Must Fix Before Public Launch
5. **Fallback Credentials & Dev URLs in Production Code**
   - **Affected:** `frontend/lib/core/config/supabase_config.dart`, `frontend/lib/core/constants/app_constants.dart`, `frontend/android/app/src/main/AndroidManifest.xml`
   - **Why it matters:** `usesCleartextTraffic="true"` triggers Play Store security flags; unused local dev URLs (`10.0.2.2`, `localhost`) should be cleaned up.
   - **Recommended fix:** Set `usesCleartextTraffic="false"` and remove unused local dev URLs in `AppConstants`.
   - **Estimated effort:** 1 hour.

6. **Client-Only Duplicate Check & Client-Side Gemini Key Passing**
   - **Affected:** `frontend/lib/providers/contact_provider.dart`, `frontend/lib/providers/scan_provider.dart`, `supabase/functions/extract-card/index.ts`
   - **Why it matters:**
     - Concurrent saves or offline/multiple devices can bypass client-side duplicate checks (also `findDuplicateContact` loads all user contacts into memory on every save).
     - `extract-card` reads `geminiApiKey` from the request body instead of fetching `profiles.gemini_api_key` server-side via the caller's JWT.
   - **Recommended fix:** Have `extract-card` look up `gemini_api_key` server-side from `profiles` for `userId`, and add a lightweight SQL RPC or normalized phone/email index for duplicate checks.
   - **Estimated effort:** 0.5 day.

7. **Contact Deletion Leaves Orphaned Storage Images & `business_cards` Rows**
   - **Affected:** `frontend/lib/providers/contact_provider.dart`
   - **Why it matters:** `deleteContact` deletes only from `contacts`, leaving images in Supabase Storage and rows in `business_cards`.
   - **Recommended fix:** Delete linked `business_cards` row and storage objects (`storage_path`, `back_storage_path`) when a contact is deleted.
   - **Estimated effort:** 2 hours.

---

### P2: Medium — Can Be Addressed After Initial Launch
8. **Deprecated `EnableImpeller="false"` Flag in `AndroidManifest.xml`**
   - **Affected:** `frontend/android/app/src/main/AndroidManifest.xml`
   - **Why it matters:** Deprecated in current Flutter; test on target Android devices and remove if stable.
   - **Estimated effort:** 1 hour.

9. **Batch Mode Supports Front Image Only**
   - **Affected:** `frontend/lib/screens/scanner/batch_review_screen.dart`
   - **Why it matters:** Single scan supports front + back images, whereas batch review only handles front images.
   - **Estimated effort:** 0.5–1 day.

10. **First-Time User Onboarding / Demo Guidance & Registration Link**
    - **Affected:** `frontend/lib/screens/auth/login_screen.dart`
    - **Why it matters:** If public users download from Play Store without an Admin creating their account, `LoginScreen` currently has no link to `RegisterScreen` (unless ScanX is strictly B2B invite-only).
    - **Estimated effort:** 1–2 hours.

---

## D. Google Play Store Checklist

| Requirement | Current Status | Notes |
| :--- | :--- | :--- |
| **Production `applicationId`** | ❌ Missing | Currently `com.businesscard.scanner.frontend` |
| **Release Signing (`upload-keystore.jks`)** | ❌ Missing | `build.gradle.kts` still uses `debug` signing |
| **Signed `.aab` (`appbundle`)** | ❌ Not Ready | Requires release keystore first |
| **Target & Min Android SDK** | ⚠️ Verify | Uses `flutter.targetSdkVersion` / `flutter.minSdkVersion` (ensure Play Store target API 35+) |
| **App Icon & Splash Screen** | ✅ Present | `ScanX` icon & `SplashScreen` configured |
| **Camera & Media Permissions** | ✅ Present | `CAMERA`, `READ_MEDIA_IMAGES`, `POST_NOTIFICATIONS`, `<queries>` |
| **Privacy Policy URL** | ❌ Missing | Must be hosted publicly & linked in Play Console + app |
| **Data Safety Declaration** | ❌ Missing | Must declare Camera, Images, Contacts, Name/Email/Phone, & Gemini AI processing |
| **Account Deletion (In-App + Web URL)** | ❌ Missing | Mandatory for apps with accounts |
| **App Content / Closed Testing (12 testers / 14 days)** | ❌ Pending | Required for new personal Play Console accounts |

---

## E. Final Action Plan

### 1. Must Fix Before Closed Beta Testing
1. Configure production `applicationId` and release keystore (`key.jks`) + build signed `.aab`.
2. Make `business-cards` Storage bucket private with signed URLs + owner/admin RLS.
3. Have `extract-card` read `profiles.gemini_api_key` server-side instead of trusting client-sent keys.
4. Set `usesCleartextTraffic="false"` in `AndroidManifest.xml`.
5. Run real-device stress tests (offline, slow network, Gemini 429/failure, 20-card batch, low-RAM device).

### 2. Must Fix Before Public Play Store Launch
1. Implement **In-App Delete Account** + external account deletion request webpage.
2. Publish **Privacy Policy** URL and complete Play Console **Data Safety** & **App Content** declarations.
3. Add rate limiting / cooldown to `forgot_password` in `admin-users`.
4. Clean up storage images & `business_cards` on `deleteContact` and add DB-level duplicate protection.
5. Decide & wire public `RegisterScreen` link if open to self-signup (or document B2B invite-only access for Play Reviewers, providing a demo reviewer account).

### 3. Can Be Developed After Launch
1. Add back-side image capture support in Batch Scan.
2. Remove deprecated `EnableImpeller="false"` flag after GPU compatibility testing.
3. Code-split `web/` bundle (`manualChunks`) to reduce initial JS chunk size.

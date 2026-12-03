# Business Card Scanner & CRM App — Project Summary

A **serverless Flutter + Supabase** mobile application for scanning business cards with Google ML Kit, extracting structured contact details, managing a personal CRM directory, and administering users and scanned cards via an Admin Panel with Role-Based Access Control (RBAC).

---

## 1. Tech Stack & Architecture

- **Frontend:** Flutter (`frontend/lib/`), `provider` state management, `supabase_flutter`, `flutter_dotenv`
- **OCR & Scanning:**
  - `google_mlkit_document_scanner` (auto edge detection, perspective correction, single & multi-page scanning)
  - `google_mlkit_text_recognition` (on-device Latin OCR)
  - Custom fallback camera & cropping (`camera`, `image_picker`, `image`)
- **Backend (Serverless Supabase):**
  - **PostgreSQL + RLS:** `profiles`, `business_cards`, `contacts`
  - **Storage:** `business-cards` public bucket (`<user_id>/<filename>`)
  - **Edge Functions (Deno):** `extract-card` and `admin-users`

---

## 2. Database & Backend (`supabase/`)

### SQL Migrations
- `supabase/migrations/001_initial_schema.sql`
  - Creates `profiles`, `business_cards`, and `contacts` tables with Row Level Security (RLS) policies scoped to `auth.uid() = user_id`.
  - Auto-creates `profiles` on signup via `handle_new_user()` trigger.
  - Defines `get_dashboard_stats()` RPC (`totalScannedCards`, `totalContacts`, `totalCompanies`, `recentContactsCount`).
  - Configures the `business-cards` Storage bucket and folder-scoped policies.
- `supabase/migrations/002_admin_rbac.sql`
  - Adds `role` (`'user'` / `'admin'`), `is_active`, and `last_active_at` to `profiles`.
  - Adds `is_admin()` helper, privilege-escalation trigger (`prevent_profile_privilege_escalation()`), and Admin RLS policies across `profiles`, `business_cards`, `contacts`, and `storage.objects`.
  - Defines `get_admin_dashboard_stats()`, `get_admin_users_summary(...)`, and `admin_confirm_user_email(UUID)`.
- `supabase/migrations/003_sync_cards_to_contacts.sql`
  - Idempotent backfill script inserting missing `contacts` rows for any unlinked `business_cards` rows.

### Edge Functions
- `supabase/functions/extract-card/index.ts` & `supabase/functions/extract-card/cardParser.ts`: Parses single (`{ rawText, lineData }`) or batch (`{ cards: [...] }`) OCR text into structured contact fields (company, person(s), designation, phones, email, website, address, city, state, GST, services).
- `supabase/functions/admin-users/index.ts`: Admin user management actions (`create_user`, `update_user`, `toggle_status`).

---

## 3. Flutter Application Structure (`frontend/lib/`)

### Core & Services
- `core/config/supabase_config.dart`: Initializes Supabase from `.env`.
- `core/services/supabase_storage_service.dart`: Uploads front/back card images to `business-cards` bucket and inserts `business_cards` records.
- `core/utils/document_scanner_helper.dart`: Launches Google ML Kit Document Scanner for single (`pageLimit: 1`) and batch (`pageLimit: 25`) modes, normalizing `file://` URIs.
- `core/utils/card_crop_helper.dart`: `autoCropWithOcr` / `autoCropToCard` for boundary detection & background removal while preserving OCR text.
- `core/utils/local_card_parser.dart`: On-device fallback parser when offline or if the Edge Function is unavailable.
- `core/utils/vcf_helper.dart`: Generates `.vcf` vCard strings for sharing/exporting contacts.

### State Providers
- `providers/auth_provider.dart`: Auth status, login, register, profile updates, password change, role (`admin` / `user`), and `is_active` enforcement.
- `providers/scan_provider.dart`: Single-card ML Kit OCR (`_recognizeWithRetry` with EXIF-baked fallback) + `extract-card` / `LocalCardParser` extraction.
- `providers/contact_provider.dart`: CRUD, batch insert (`createBatchContacts`), search, company filter, and sorting on `contacts`.
- `providers/dashboard_provider.dart`: Fetches user dashboard stats (`get_dashboard_stats`) and recent contacts/cards.
- `providers/admin_provider.dart`: Admin dashboard stats, user list filtering/CRUD, user-wise & global scanned card queries with race-condition request guard (`_cardsRequestId`).

### User Screens
- **Startup & Auth:** `screens/splash_screen.dart`, `screens/auth/login_screen.dart`, `screens/auth/register_screen.dart`
- **Navigation & Dashboard:** `screens/main_navigation_screen.dart` (`Home`, `Single Scan`, `Batch Scan`, `Contacts`, `Profile`), `screens/dashboard/dashboard_screen.dart`
- **Scanner Flow:**
  - Single scan: `DocumentScannerHelper` → `screens/scanner/ocr_processing_screen.dart` → `screens/contacts/extracted_details_screen.dart` (uploads to `business_cards` on **Save Contact to CRM**).
  - Batch scan: `DocumentScannerHelper` → `screens/scanner/batch_review_screen.dart` (OCR + `Needs Review` error visibility + batch edit/save).
  - Fallback camera screens: `screens/scanner/scanner_screen.dart`, `screens/scanner/batch_scanner_screen.dart`, `screens/scanner/crop_screen.dart`.
- **Contacts & Profile:**
  - `screens/contacts/contact_list_screen.dart`, `screens/contacts/contact_details_screen.dart` (aligned with Admin card detail layout including Scan Info & Raw OCR Text), `screens/contacts/edit_contact_screen.dart`
  - `screens/profile/profile_screen.dart`, `screens/profile/change_password_dialog.dart`

### Admin Panel Screens (`frontend/lib/screens/admin/`)
- `admin_navigation_screen.dart`: Admin bottom navigation (`Dashboard`, `Users`, `Cards`, `Profile`, `Logout`).
- `admin_dashboard_screen.dart`: 4 platform stat cards + Recent User Activity.
- `admin_users_screen.dart`: User search, date/status filters, create/edit/activate/deactivate users.
- `admin_user_details_screen.dart`: User-specific scanned business cards monitor.
- `admin_scanned_cards_screen.dart`: Global scanned cards monitor across all users.
- `admin_card_detail_screen.dart`: Full card zoom, owner/scan metadata, extracted details, and raw OCR text.
- `widgets/admin_shared_widgets.dart`: Shared admin badges, image widgets, and filter helpers.

---

## 4. Android Configuration
- `frontend/android/app/src/main/AndroidManifest.xml`: Camera/media/internet permissions, `EnableImpeller = false`, and `com.google.mlkit.vision.DEPENDENCIES = ocr`.
- `frontend/android/app/build.gradle.kts` & `frontend/android/app/proguard-rules.pro`: Release build config (`isMinifyEnabled = false`, `androidx.concurrent:concurrent-futures:1.2.0`).

---

## 5. Build Command
```powershell
cd "E:\projects\Business Card Scanner App\frontend"
flutter build apk --release
```
Output APK: `frontend/build/app/outputs/flutter-apk/app-release.apk`

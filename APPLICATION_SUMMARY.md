# Business Card Scanner & Contact CRM — Application Summary

## 1. Architecture Overview
- **100% Serverless (Flutter + Supabase):** No Node.js or MongoDB backend server is required.
- **Frontend:** Flutter Android app using `provider` for state management, `supabase_flutter` for backend operations, `flutter_dotenv` for `.env` configuration, and Google ML Kit for on-device document scanning and OCR.
- **Cloud Backend (Supabase):**
  - **Authentication:** Supabase Auth (email/password + `profiles` table).
  - **Database:** Supabase PostgreSQL (`profiles`, `business_cards`, `contacts`) protected by Row Level Security (RLS).
  - **File Storage:** Supabase Storage (`business-cards` bucket) for front/back business card photos.
  - **Card Parsing:** Supabase Edge Function (`extract-card`) with an automatic on-device Dart fallback parser.

---

## 2. Supabase Backend (`supabase/`)
- **Database Schema, RLS & Storage:** `supabase/migrations/001_initial_schema.sql`
  - `profiles`: Stores user name, email, and mobile; auto-populated on signup via `handle_new_user()` trigger on `auth.users`.
  - `business_cards`: Stores `original_image`, `back_image`, `storage_path`, `back_storage_path`, `extracted_text`, and `processing_status`.
  - `contacts`: Stores `person_name`, `company_name`, `designation`, `phone`, `alternative_phone`, `email`, `website`, `address`, `city`, `state`, `country`, `gst_number`, `category`, `services_offered`, `notes`, `card_image_url`, `back_image_url`, and `business_card_id`.
  - Row Level Security (RLS) policies ensure users only access their own data and their own `<user_id>/` folder in the `business-cards` Storage bucket.
  - `get_dashboard_stats()` RPC function computes `totalScannedCards`, `totalContacts`, `totalCompanies`, and `recentContactsCount`.
- **OCR Parsing Edge Function:** `supabase/functions/extract-card/index.ts` & `cardParser.ts`
  - Supports both single-card (`{ rawText, lineData }`) and batch (`{ cards: [...] }`) extraction.

---

## 3. Flutter Application (`frontend/`)

### Configuration & Core Utilities
- `frontend/.env`: Stores `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
- `frontend/lib/core/config/supabase_config.dart`: Loads Supabase credentials from `.env` (loaded in `frontend/lib/main.dart`).
- `frontend/lib/core/services/supabase_storage_service.dart`: Uploads front/back card images to the `business-cards` Storage bucket and inserts records into `business_cards`.
- `frontend/lib/core/utils/document_scanner_helper.dart`: Launches Google ML Kit Document Scanner for real-time 4-corner edge detection, perspective straightening, and background/desk removal.
- `frontend/lib/core/utils/card_crop_helper.dart`: Auto-crops card boundaries for fallback camera/gallery captures.
- `frontend/lib/core/utils/local_card_parser.dart`: On-device fallback parser when offline or before the Edge Function is deployed.
- `frontend/lib/core/utils/vcf_helper.dart`: Generates vCard 3.0 (`.vcf`) strings locally for contact sharing.

### State Providers (`frontend/lib/providers/`)
- `auth_provider.dart`: Session check, register, login, profile update, password change, and logout via Supabase Auth & `profiles`.
- `contact_provider.dart`: Contact CRUD, batch insert, search, company filter chips, sorting, pagination, and local VCF generation.
- `dashboard_provider.dart`: Fetches `get_dashboard_stats()` RPC and recent contacts/cards.
- `scan_provider.dart`: Runs Google ML Kit OCR, uploads card images to Supabase Storage, and invokes `extract-card` (with local parser fallback).

### Screens & User Flows (`frontend/lib/screens/`)
- **Auth:** `splash_screen.dart`, `auth/login_screen.dart`, `auth/register_screen.dart`
- **Navigation & Home:** `main_navigation_screen.dart` (5-tab bottom bar: **Home**, **Single Scan**, **Batch Scan**, **Contacts**, **Profile**) & `dashboard/dashboard_screen.dart`
- **Single Scan Flow:** Native Document Scanner (or `scanner_screen.dart` / `crop_screen.dart`) → `ocr_processing_screen.dart` → `contacts/extracted_details_screen.dart` → Save to Supabase.
- **Batch Scan Flow:** Multi-card Native Document Scanner (or `batch_scanner_screen.dart`) → `scanner/batch_review_screen.dart` (tap-to-zoom card preview, edit modal, approve/remove checkboxes) → Bulk upload & save to Supabase.
- **Contacts & Details:** `contacts/contact_list_screen.dart` (with card thumbnails in `widgets/contact_card.dart`), `contacts/contact_details_screen.dart` (card photo header with tap-to-zoom & photo attach/change, Call/Email/Website/Share actions), and `contacts/edit_contact_screen.dart`.
- **Profile:** `profile/profile_screen.dart` (user info, change password, Supabase Cloud Backend status, logout).

---

## 4. Setup & Run Commands
1. Run `supabase/migrations/001_initial_schema.sql` in **Supabase Dashboard → SQL Editor**.
2. Add your `SUPABASE_ANON_KEY` in `frontend/.env`.
3. *(Optional)* Deploy the Edge Function:
   ```powershell
   npx supabase login
   npx supabase link --project-ref hhhrrjlrqwyeepsacroc
   npx supabase functions deploy extract-card
   ```
4. Run on your connected Android device:
   ```powershell
   cd frontend
   ./flutter run
   ```

# ScanX — Business Card Scanner & Contact Manager

**By CodnestX Business Systems**

## 1. Project Overview

**ScanX** is a full-stack, cross-platform Business Card Scanner, Contact CRM, and Admin Management platform powered by **Flutter**, **React + TypeScript**, **Supabase**, and **Gemini AI**. It enables users and sales teams to scan physical business cards (single or batch, front and back), extract structured contact details using on-device OCR (`google_mlkit_text_recognition`) + Gemini AI, prevent duplicate entries by phone/email, manage a searchable contacts directory, and export contacts directly to native Excel (`.xlsx`) spreadsheets.

---

## 2. System Components

| Component | Location | Tech Stack | Purpose |
| :--- | :--- | :--- | :--- |
| **Mobile & Web App** | `frontend/` | Flutter (Dart `^3.14.0`), Provider, ML Kit | Card scanning, OCR + Gemini extraction, duplicate detection, Contacts CRM, `.xlsx` export, Mobile Admin Panel |
| **Web Admin Panel** | `web/` | React 19, TypeScript, Vite, React Router | Route-based, module-structured Admin Web Portal (`/login`, `/dashboard`, `/users`, `/users/:userId`, `/cards`, `/profile`) |
| **Backend & Edge Functions** | `supabase/` | Supabase Auth, PostgreSQL (RLS + RPCs), Storage, Deno Edge Functions | User management + Gmail SMTP emails (`admin-users`), Gemini card extraction (`extract-card`), DB migrations (`001`–`005`) |

---

## 3. Core Features

### User App (`frontend/`)
- **Authentication & First-Login Security:**
  - Email or Login ID sign-in, plus **Forgot Password?** (automatically generates a 6-character temporary password and emails it via Gmail SMTP).
  - First-time login / password reset redirects users to **Set New Password** before entering the app.
- **Home Dashboard:** Quick-scan hero card, personal scan/contact statistics, and recent contacts overview.
- **Single & Batch Card Scanning:**
  - Google ML Kit Document Scanner (`google_mlkit_document_scanner`) with 4-corner edge detection, perspective correction, and front/back card capture.
  - On-device OCR (`google_mlkit_text_recognition`) combined with **Gemini AI** (`extract-card` Edge Function) using each user's assigned `gemini_api_key`.
- **Smart Extraction & Review:**
  - Extracts **Company Name**, **Person Name**, **Person 2 Name**, **Designation**, **Mobile / Alt Phone**, **Email**, **Website**, **Business Address** (auto-expanding multiline field), **City**, **State**, **Country**, **GST Number**, **Services Offered**, and **Notes**.
- **Duplicate Contact Detection:**
  - Checks normalized **Mobile Number** (last 10 digits) and **Email ID** before saving in both **Single Scan** (shows *Contact Already Exists* dialog with *View Existing*) and **Batch Scan** (skips DB & in-batch duplicates).
- **Contacts Directory & Native Excel (`.xlsx`) Export:**
  - Searchable and sortable directory with one-tap Call & Email actions and zoomable front/back card images.
  - Pure-Dart OOXML `.xlsx` export (`xlsx_export_helper.dart`) saving directly to Android **Downloads** via `MediaStore.Downloads` (`MainActivity.kt`) with system notification, or direct download on Web.

### Admin Panel (`web/` & `frontend/lib/screens/admin/`)
- **Admin Dashboard:** Platform statistics (Total Users, Active Users, Scanned Cards, Total Contacts) and Recent User Activity with per-user card counts.
- **User Management:**
  - Search, status filter (`All`, `Active`, `Inactive`), and date-range filters.
  - **Create User** with auto-generated 6-character temporary password, **Gemini API Key** assignment, and automatic Gmail SMTP welcome email.
  - **Edit User Profile** (Name, Mobile, Gemini API Key), **Resend Login Email**, **Activate / Deactivate**, and per-user **User Details** view.
- **Scanned Cards Explorer & Filtered Excel Export:**
  - Search and filter all scanned cards by user, status, and date range; inspect front/back images and extracted details.
  - **Export Excel (`.xlsx`)** exports only the selected/filtered user's contacts when filtered, or all contacts when **All Users** is selected.

---

## 4. Database & Edge Functions (`supabase/`)

### Migrations (`supabase/migrations/`)
- `001_initial_schema.sql` — `profiles`, `business_cards`, `contacts` tables, triggers, and RLS policies.
- `002_admin_rbac.sql` — Admin role & active status, `is_admin()`, `get_admin_dashboard_stats()`, `get_admin_users_summary()`, and `service_role` grants.
- `003_sync_cards_to_contacts.sql` — Syncing scanned cards and contacts.
- `004_extraction_metadata.sql` — Extraction method, model, and confidence metadata.
- `005_user_gemini_api_key.sql` — Per-user `gemini_api_key` column on `public.profiles`.

### Edge Functions (`supabase/functions/`)
- **`admin-users/index.ts`**:
  - `forgot_password` (public, sends 6-char temporary password via pure-Deno Gmail SMTP STARTTLS).
  - `create_user`, `update_user`, `toggle_status`, `resend_credentials` (admin JWT verified).
- **`extract-card/index.ts` & `geminiExtractor.ts`**:
  - Single and batch card AI extraction using the user's `geminiApiKey` (returns an error if the user has no Gemini API key assigned).

---

## 5. Architecture & Folder Structure

- **`frontend/lib/`** — `core/` (config, theme, `.xlsx` & scanner utils), `models/`, `providers/` (`AuthProvider`, `ContactProvider`, `ScanProvider`, `DashboardProvider`, `AdminProvider`), `screens/`, `widgets/`.
- **`web/src/`** — Module-based React + TypeScript architecture:
  - `app/` (`App.tsx`, `AuthContext.tsx`, `ToastContext.tsx`)
  - `routes/` (`AppRouter.tsx`, `ProtectedRoute.tsx`)
  - `modules/` (`auth/`, `dashboard/`, `users/`, `cards/`, `profile/`)
  - `shared/` (`AdminLayout.tsx`, `CardDetailModal.tsx`, `supabase.ts`, `admin.ts`, `exportExcel.ts`)

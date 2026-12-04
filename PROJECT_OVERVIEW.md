# ScanX — Business Card Scanner & Contact Manager

**By CodnestX Business Systems**

## 1. Project Overview

**ScanX** is a cross-platform Business Card Scanner and Contact Management application built with **Flutter** and **Supabase**. It enables individuals, sales teams, and administrators to digitize physical business cards (front and back), extract structured contact details using on-device OCR (`google_mlkit_text_recognition`) and local parsing, manage a searchable contacts directory, and export contacts directly to native Excel (`.xlsx`) spreadsheets.

---

## 2. Core Features

### User Features
- **Authentication & Profile:** Email/Login ID sign-in, account registration, profile details, and password management.
- **Home Dashboard:** Quick-scan hero card, personal scan/contact statistics, and recent contacts overview.
- **Single & Batch Card Scanning:**
  - Document scanning and cropping (`google_mlkit_document_scanner`, `camera`, `image_picker`, `image`).
  - Supports **Front & Back** card capture in both single-scan and batch-scan workflows.
- **Smart OCR Extraction & Review:**
  - Extracts **Person Name**, **Person 2 Name (Optional)**, **Company Name**, **Designation**, **Mobile / Alt Phone**, **Email**, **Website**, **Address**, **City**, **State**, **Country**, **GST Number**, **Services Offered**, and **Notes**.
  - Displays extraction confidence and lets users edit or swap fields before saving.
- **Contacts Directory:**
  - Search by name, company, email, or phone, and sort by newest, oldest, name, or company.
  - One-tap call and email actions, plus full card image zoom view (front & back).
- **One-Click Native Excel (`.xlsx`) Export:**
  - Pure-Dart OOXML `.xlsx` generator (`frontend/lib/core/utils/xlsx_export_helper.dart`) that exports all contacts row-wise without external dependencies.
  - Saves directly to **Downloads** on Android (via `MediaStore.Downloads` on Android Q+ in `MainActivity.kt`) with a system notification that opens the `.xlsx` file in spreadsheet apps, and triggers direct file download on Web.

### Admin Features (Role-Based Access Control)
- **Admin Dashboard:** Platform-wide statistics (Total Users, Active Users, Scanned Cards, Total Contacts) and recent user activity.
- **User Management:** View all users, search/filter users, create/edit users, activate/deactivate accounts, and drill into any user's profile and scanned cards.
- **Scanned Cards Explorer:** Browse all scanned cards across users, filter by user, date range (preset or custom), and status, inspect card details, and export filtered/user-specific or all contacts to `.xlsx`.

---

## 3. Tech Stack & Architecture

- **Frontend:** Flutter (Dart SDK `^3.14.0`) with `provider` state management, supporting Android, Web, and Desktop targets.
- **OCR & Image Processing:** `google_mlkit_text_recognition`, `google_mlkit_document_scanner`, `camera`, `image_picker`, `image`.
- **Backend & Database:** **Supabase** (`supabase_flutter`) for authentication, PostgreSQL database, Row-Level Security / Admin RBAC, and card image storage.
  - Database migrations in `supabase/migrations/`:
    - `001_initial_schema.sql`
    - `002_admin_rbac.sql`
    - `003_sync_cards_to_contacts.sql`
    - `004_extraction_metadata.sql`
- **Native Android Integration:** Kotlin `MethodChannel` (`com.scanx.app/download`) in `frontend/android/app/src/main/kotlin/com/businesscard/scanner/frontend/MainActivity.kt` for MediaStore Downloads saving and notification intents.

---

## 4. Key Directories

- `frontend/lib/screens/` — Auth, Dashboard, Scanner, Contacts, Profile, and Admin UI screens.
- `frontend/lib/providers/` — `AuthProvider`, `DashboardProvider`, `ContactProvider`, `AdminProvider`.
- `frontend/lib/core/utils/` — OCR parsing, cropping helpers, `.xlsx` export, and web/mobile downloaders.
- `frontend/lib/models/` — Contact and Admin data models.

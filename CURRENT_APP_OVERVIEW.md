# ScanX — Current Application Overview

**Company:** CodnestX Business Systems  
**Architecture:** Flutter (Mobile & Web) + React 19 / TypeScript / Vite (Admin Web) + Supabase (Auth, PostgreSQL, Storage, Edge Functions, Cron) + Google ML Kit + Gemini AI + Razorpay

---

## 1. Flutter Mobile & Web App (`frontend/`)

### Navigation & Shell
- **5-Tab Bottom Navigation** (`frontend/lib/screens/main_navigation_screen.dart`):
  - **Home** (`DashboardScreen`)
  - **Business Cards** (`ContactListScreen`)
  - **Scan** (central action opening **Choose Scan Mode**: *Scan Business Card*, *Batch Scan Cards*, *Scan QR / Barcode*, *Scan Document (AI & PDF)*)
  - **QR Studio** (`QrDashboardScreen`)
  - **Profile** (`ProfileScreen`)
- **Full-Height Hamburger Menu (`Drawer`)**:
  - Displays user's real profile photo (or initial), **Document Library (PDFs)**, and **Log Out**.

### Business Card Scanner & Contact CRM
- **Single & Batch Card Scanning:** Google ML Kit Document Scanner + OCR + Gemini AI extraction (`extract-card`), supporting front & back images.
- **Contact Management:** Review, edit, save, search, sort, duplicate detection (phone/email), Call/Email/Website actions, and Excel (`.xlsx`) export.
- **Card Folders / Event Organization:**
  - Create expo/event folders (e.g. `25/12/2026 Ahmedabad IIM Expo`) in **Contacts Directory**.
  - Assign a folder when saving a single card (`ExtractedDetailsScreen`) or all cards in a batch (`BatchReviewScreen`).
  - Filter and share all contacts in a selected folder.

### Universal QR & Barcode Studio (`frontend/lib/features/qr_scanner/`)
- **Scan QR / Barcode:** Google ML Kit Barcode Scanning (`BarcodeFormat.all`) with torch toggle, camera switch, gallery image scan, multi-code picker, and Web paste fallback.
- **Instant Local Parsing + Gemini AI:** Parses vCard, Wi-Fi, UPI, URL, Event, 1D/2D barcodes, and plain text locally, with on-demand **Analyze with Gemini AI** (`extract-qr`).
- **QR Scan History:** Paginated Supabase scan history with search, category filters, delete item, and clear all.

### AI Document Scanner & Clean White PDF Manager (`frontend/lib/features/document_scanner/`)
- **Direct Document Scan:** Tapping **Scan Document (AI & PDF)** opens the camera scanner directly and navigates to **AI Document Review**.
- **Gemini AI Transcription (`extract-document`):** Transcribes handwritten notes, letters, invoices, and printed documents directly from the scanned image into clean computer-typed text (`cleanedText`), auto-classifies the document, and extracts structured invoice tables.
- **Clean White A4 PDF (`DocumentPdfService.generateCleanWhitePdf`):** Generates a formatted white A4 PDF (title, category, summary, invoice table, and computer-typed content) without raw camera photo backgrounds.
- **Document Library:** Search, sort, grid/list toggle, delete, computer-typed document viewer, **View PDF** (opens in external PDF viewer such as Google Drive PDF Viewer), and **Share PDF**.

### Profile & Razorpay Subscriptions
- **Profile Management:** Full-screen **Edit Profile** (`edit_profile_screen.dart` with photo upload, name, mobile) and **Change Password** (`change_password_screen.dart`).
- **Subscriptions & Payments:** Dynamic **Premium Plans**, **My Subscription** status/expiry/payment history, and **Razorpay Checkout** (Android/iOS + Web) verified via `create-payment-order` and `verify-payment`.

---

## 2. Supabase Backend (`supabase/`)

### Database Migrations (`supabase/migrations/`)
- `001_initial_schema.sql`: `profiles`, `business_cards`, `contacts`, `business-cards` Storage bucket, RLS.
- `002_admin_rbac.sql`: Admin roles, `is_admin()`, privilege-escalation trigger, Admin RPCs.
- `003_sync_cards_to_contacts.sql`: Card-to-contact synchronization.
- `004_extraction_metadata.sql`: Extraction metadata columns.
- `005_user_gemini_api_key.sql`: Per-user `gemini_api_key` support.
- `006_subscriptions_razorpay.sql`: `subscription_plans`, `subscriptions`, `payments`, `user_entitlements`, `subscription_events`, `billing_audit_logs`, and hourly expiry Cron.
- `007_profile_avatar.sql`: `profiles.avatar_url`.
- `008_qr_scans.sql`: `public.qr_scans` + RLS.
- `009_qr_share_links.sql`: `public.qr_share_links` + atomic `consume_qr_share_token`.
- `010_scanned_documents.sql`: `scanned-documents` private Storage bucket + `public.scanned_documents` + RLS.
- `011_contact_folders.sql`: `contacts.folder_name` + index.

### Edge Functions (`supabase/functions/`)
- `extract-card`, `extract-qr`, `extract-document`
- `admin-users`
- `create-payment-order`, `verify-payment`, `razorpay-webhook`, `get-my-subscription`, `admin-manage-subscriptions`
- `create-qr-share`, `get-qr-share`, `consume-qr-share`, `revoke-qr-share`, `list-qr-shares`

---

## 3. React Admin Panel (`web/`)
- **Admin Modules:** Dashboard, Users Management, Scanned Cards Explorer + Excel export, and Subscriptions (**Subscription Dashboard**, **Premium Plans**, **Customer Subscriptions**, **Payment History**, **Premium Features**).
- **Public Share Page:** `/share/:token` (`web/src/modules/share/PublicSharePage.tsx`) with ScanX branding.

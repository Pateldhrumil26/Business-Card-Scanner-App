# ScanX — UI Design System & Screen Summary

**By CodnestX Business Systems**

## 1. Color Palette (`AppColors`)

Defined in `frontend/lib/core/constants/app_colors.dart`:

| Category | Token | Hex | Usage |
| :--- | :--- | :--- | :--- |
| **Primary Navy** | `primary` | `#0F172A` | Deep Slate Navy — selected nav icons, headers, primary dark accents, shadows |
| | `primaryLight` | `#1E293B` | Secondary dark surfaces |
| | `primaryDark` | `#020617` | Deepest dark tone |
| **Brand & Accent** | `brandBlue` | `#056BEB` | Main `ElevatedButton` background, primary CTA buttons |
| | `accent` | `#2563EB` | Focused input borders, interactive blue highlights |
| | `accentLight` | `#60A5FA` | Soft blue highlights |
| **Neutrals** | `background` | `#F8FAFC` | Clean light canvas (`Scaffold` background across all screens) |
| | `surface` | `#FFFFFF` | Pure white cards, `AppBar`, `BottomNavigationBar`, `TextField` fill |
| | `surfaceVariant` | `#F1F5F9` | Subtle tinted containers & chips |
| **Typography** | `textPrimary` | `#0F172A` | Headings, field values, primary titles |
| | `textSecondary` | `#64748B` | Subtitles, field labels, unselected nav items |
| | `textMuted` | `#94A3B8` | Input hints & placeholders |
| **Status** | `success` | `#10B981` | Active user badges, completed scan chips, success snackbars |
| | `warning` | `#F59E0B` | Warning states |
| | `error` | `#EF4444` | Validation errors, error borders, logout/destructive actions |
| | `info` | `#3B82F6` | Informational badges |
| **Borders** | `border` | `#E2E8F0` | 1px card borders, dividers, default input outlines |
| | `borderLight` | `#F1F5F9` | Light inner dividers |
| **Scanner** | `scannerOverlay` | `#99000000` | Translucent dark camera overlay |
| | `scannerGuide` | `#38BDF8` | Sky-blue scanner frame guide |

---

## 2. Theme, Shape & Typography (`AppTheme.lightTheme`)

Defined in `frontend/lib/core/constants/app_theme.dart`:

- **Material 3** light theme with flat, crisp `elevation: 0` surfaces and `1px` `#E2E8F0` borders instead of heavy drop shadows.
- **AppBar:** White (`#FFFFFF`), `elevation: 0`, left-aligned title (`18px`, `FontWeight.w700`, `letterSpacing: -0.3`).
- **Cards:** Pure white (`#FFFFFF`), `borderRadius: 12`, `1px` `#E2E8F0` border, zero elevation.
- **Buttons:**
  - `ElevatedButton`: `#056BEB` fill, white text (`15px`, `w600`), `borderRadius: 10`, padding `20×14`.
  - `OutlinedButton`: `#0F172A` text, `1.5px` `#E2E8F0` border, `borderRadius: 10`.
- **Inputs:** White filled (`#FFFFFF`), `borderRadius: 10`, `1px` `#E2E8F0` border (`1.5px` `#2563EB` on focus, `#EF4444` on error).
- **Bottom Navigation Bar:** White (`#FFFFFF`), `BottomNavigationBarType.fixed`, `elevation: 8`, `#0F172A` active / `#64748B` inactive (`12px` labels; `11px` on Admin nav).

---

## 3. Motion, Loading & Feedback

- **Splash Screen:** Uses `flutter_spinkit` loading indicator with a `1500ms` startup transition (`frontend/lib/screens/splash_screen.dart`).
- **Pull-to-Refresh:** Standard `RefreshIndicator` on Home Dashboard, Contacts Directory, Admin Dashboard, and Admin Scanned Cards.
- **Inline Progress Feedback:**
  - `CircularProgressIndicator` in AppBar download buttons during `.xlsx` export (`contact_list_screen.dart`, `admin_scanned_cards_screen.dart`, `admin_user_details_screen.dart`).
  - `LinearProgressIndicator` / processing screen (`ocr_processing_screen.dart`) during card OCR extraction.
- **Transitions & Overlays:** Standard Material page transitions, modal bottom sheets (`DraggableScrollableSheet` for Admin filters), and zoomable card image dialogs.

---

## 4. Where UI Patterns Are Used Across Screens

### User Screens
- **Splash & Auth** (`splash_screen.dart`, `login_screen.dart`, `register_screen.dart`): Centered **ScanX** logo (`assets/images/app_logo.png`), clean white card/form inputs, `#056BEB` / `#0F172A` CTA buttons.
- **Navigation Shell** (`main_navigation_screen.dart`): 5-item bottom bar (`Home`, `Single Scan`, `Batch Scan` highlighted center action, `Contacts`, `Profile`).
- **Home Dashboard** (`dashboard_screen.dart`):
  - AppBar with `app_logo.png` + user greeting.
  - Hero banner using `assets/images/hero_bg.png` (`borderRadius: 16`, white typography, subtle `#0F172A` shadow).
  - Stat cards (`StatCard`) + recent `ContactCard` list.
- **Scanner & Review** (`crop_screen.dart`, `ocr_processing_screen.dart`, `batch_review_screen.dart`, `extracted_details_screen.dart`):
  - Card image preview (front/back), confidence badge, structured form fields (Company, Person 1 & 2, Phones, Email, Website, Address, City, State, Country, GST, Services, Notes).
- **Contacts** (`contact_list_screen.dart`, `contact_details_screen.dart`, `edit_contact_screen.dart`):
  - Search bar + AppBar `.xlsx` download (`Icons.download_rounded`) + sort menu.
  - Contact cards with thumbnail, one-tap call/email icons, and clean detail view (without Raw OCR box).
- **Profile** (`profile_screen.dart`, `change_password_dialog.dart`): Initials avatar (`#0F172A`), settings tiles, and red `Log Out` card (`#EF4444`).

### Admin Screens (`frontend/lib/screens/admin/`)
- **Admin Navigation** (`admin_navigation_screen.dart`): Responsive layout — `NavigationRail` on wide screens (`>= 800px`) and 4-tab `BottomNavigationBar` on mobile (`Dashboard`, `Users`, `Cards`, `Profile`).
- **Admin Dashboard** (`admin_dashboard_screen.dart`): `System Administration` hero banner using `assets/images/hero_bg.png`, 2×2 platform `StatCard` grid, and `Recent User Activity` list.
- **Admin Users & User Details** (`admin_users_screen.dart`, `admin_user_details_screen.dart`): Searchable user cards with `Active` green status badges, user edit/create dialogs, per-user scanned cards list, and AppBar `.xlsx` export.
- **Admin Scanned Cards & Card Detail** (`admin_scanned_cards_screen.dart`, `admin_card_detail_screen.dart`): Side filter panel on desktop / bottom sheet on mobile, AppBar `.xlsx` export, front/back zoomable card viewer, owner metadata, and extracted contact details (without Raw OCR box).

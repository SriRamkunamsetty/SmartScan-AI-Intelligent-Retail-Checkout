# SmartScan AI — Complete Master Checklist

> **Audit date:** 31 December 2026  
> **Audited against:** Every tracked file in this repository (`c34a50c`) and [`README.md`](README.md)  
> **Legend:**
> - `[x]` **Done** — Implemented and working in this repository
> - `[~]` **Partial / Prototype** — UI or client-side logic exists, but still needs backend, real credentials, hardware test, or re-wiring for production
> - `[ ]` **Pending** — Not yet built in this repository

---

## Overall Progress Snapshot

| Area | Done `[x]` | Partial `[~]` | Pending `[ ]` | Status |
| :--- | :---: | :---: | :---: | :--- |
| **Basket App (Flutter)** | 13 | 6 | 3 | Strong prototype; live on Android 16 (V2318) |
| **Backend & Database (Firebase)** | 2 | 0 | 8 | Rules & setup guide ready; project not linked yet |
| **Employee Dashboard (Web / React)** | 0 | 0 | 6 | Not yet in this repository |
| **AI Features** | 4 | 1 | 3 | Live Gemini 3.5 Flash-Lite works; needs backend proxy + ML ranking |
| **Hardware & Field Setup** | 1 | 0 | 5 | Software HID listener ready; scanner not tested yet |
| **Testing & QA (11 README items + Unit Tests)** | 0 | 1 | 12 | 3 unit tests written; blocked locally by Smart App Control |
| **Production Security & Release** | 2 | 1 | 9 | Needs key rotation, release signing, real app ID & CI |
| **Documentation & Repo Hygiene** | 4 | 1 | 2 | Minor README drift & screenshot refresh needed |

---

## 1. Basket App (Flutter)

### Completed `[x]`
- [x] **Adaptive Light & Pure OLED Dark Mode** — `Palette.of(context)` with crisp white Light mode and true `#000000` OLED Dark mode (`lib/glass.dart`), matching system setting + instant rotating Sun/Moon toggle (`ThemeToggleButton`) with zero dead taps.
- [x] **Custom Brand Identity & Android Icon** — Monochrome dual-ribbon "S" logo (`assets/logo.png`) displayed on Login and installed across all 5 Android launcher mipmaps (`mdpi` → `xxxhdpi`).
- [x] **Reference Frosted `PillNav` + Smooth Fog Blur** — Single GPU `BackdropFilter` floating capsule with live Basket/Offers count badges and bottom fog scrim (`lib/glass.dart`).
- [x] **120 Hz Performance & Micro-Animations** — Removed per-card blur & continuous background loop; added `AnimatedRupees`, `FadeSlideIn`, `AnimatedSize`, and `BouncingScrollPhysics`.
- [x] **Cart Management** — Add, increment (`+`), decrement (`−`), **one-tap trash delete**, and **swipe-to-delete (`Dismissible`)** (`lib/main.dart`, `lib/store.dart`).
- [x] **Accurate Integer-Paise Money Math** — INR formatting with Indian digit grouping (`₹1,23,456.78`) and zero floating-point rounding drift (`lib/store.dart`).
- [x] **Price-Only Basket Hero Card** — Clean top total display (visible scan box, camera button, and sample chips removed as requested).
- [x] **Silent Background Bluetooth HID Scanner Listener** — Global `HardwareKeyboard` handler + invisible `1×1` IME sink works across **Basket** and **Offers** without popping up the soft keyboard, while ignoring typing inside Budget/AI/Staff inputs (`lib/main.dart`).
- [x] **Offers Browser (5 Categories)** — 19-item sample catalog across `Bakery`, `Dairy & Drinks`, `Personal Care`, `Snacks`, and `Household` with horizontal filter pills, MRP strikethrough, savings badges, and `+ Add` buttons (`lib/store.dart`, `lib/main.dart`).
- [x] **Product Details Modal Sheet** — Tap any item in Basket, Offers, or AI picks for category, brand, unit, monospace barcode, description, MRP/discount, cheaper competing brands (`Swap`/`+ Add`), qty stepper, and delete (`lib/product_detail_sheet.dart`).
- [x] **Manual Shopping Budget Helper** — Custom rupee entry (`₹1`–`₹1,00,000`) + quick presets (`₹200`–`₹2,000`), progress bar, near/over-budget warnings, and `Clear limit` (`_BudgetDialog` in `lib/main.dart`).
- [x] **Checkout Reset & Order Rejection Flow** — `Reset checkout` dialog clears all items & state; `OrderStatus.rejected` hides the QR code and shows staff remarks (`lib/main.dart`, `lib/store.dart`).
- [x] **Idle-Timeout Auto-Logout & Crash Fix** — 2-minute inactivity timer with 15s countdown dialog clears cart & logs out for shared-device privacy; stateful `_BudgetDialog` / `_AiKeyDialog` fixed `_dependents.isEmpty` assertion (`lib/main.dart`).

### Partial / Needs Backend or Re-Wiring `[~]`
- [~] **Mobile Number & 6-Digit OTP Login** (`lib/login_view.dart`) — Complete 2-step UI with 30s resend timer & validation, **but uses demo OTP `123456`**. Needs real Firebase Phone Auth.
- [~] **Cart Price Snapshots (`OrderLine`)** (`lib/store.dart`) — Snapshots `unitPricePaise`/`discountPercent` locally in memory; **must be computed/persisted server-side** in Firestore/Functions.
- [~] **Checkout Staff Verification Separation** (`lib/main.dart`) — Customer waiting screen is cleanly separated (`--dart-define=DEMO_STAFF_PANEL=false`), **but Demo Staff Console still uses hardcoded PIN `1234`** in debug builds.
- [~] **Scannable UPI QR & Cash Flow** (`lib/main.dart`) — Real QR rendered via `qr_flutter` with configurable `--dart-define=MERCHANT_UPI_ID=...`, **but defaults to demo `smartscan@upi`** and demo `UPI Paid`/`Cash Paid` buttons live inside the app when `DEMO_STAFF_PANEL=true`.
- [~] **Digital Receipt & History** (`lib/store.dart`, `lib/main.dart`) — Formatted receipt + `Copy Digital Receipt` + in-session history dialog exist, **but receipts are lost when the app restarts** (needs Firestore persistence & optional PDF/share sheet).
- [~] **Camera Barcode Scan Backup** (`lib/camera_scanner_sheet.dart`) — Fully built with `mobile_scanner` 7.5.1, torch toggle & `CAMERA` permission, **but currently unwired in the UI** after the Basket hero was simplified to price-only. Decide whether to add a subtle fallback icon (e.g., header/empty state) or remove the unused dependency to shrink APK size.

### Pending `[ ]`
- [ ] **Connect Flutter App to Live Cloud Firestore & Auth** — Replace local `const catalog` and in-memory `Cart` state with real-time Firestore streams (`firebase_core`, `firebase_auth`, `cloud_firestore`).
- [ ] **Offline / Reconnect Handling** — Queue scans gracefully and show a clear connectivity banner when store Wi-Fi/4G drops.
- [ ] **Android Kiosk / Screen Pinning Mode** — Lock basket phones to SmartScan AI (`startLockTask()` / device owner policy) so shoppers can't exit the app.

---

## 2. Backend & Database (Firebase: Auth + Cloud Firestore + Cloud Functions)

*(Project switched from planned FastAPI + Supabase to **Firebase**.)*

### Completed `[x]`
- [x] **Production Firestore Security Rules** (`firestore.rules`, 796 lines) — `rules_version = '2'`, RBAC custom claims (`employee`/`admin`), strict customer ownership, order state-machine enforcement, immutable `unitPricePaise` & `payments`/`verifications` audit trails, default deny.
- [x] **Firebase Setup Guide** (`firebase/SETUP.md`) — Documented console setup, SHA-1/SHA-256, rule deployment, and production build flags.

### Pending `[ ]`
- [ ] **Create Firebase Project & Link App** — Create project in Console, run `flutterfire configure`, add `google-services.json` & `firebase_options.dart`.
- [ ] **Enable Firebase Phone Auth (Real SMS OTP)** — Add SHA-1/SHA-256 fingerprints, configure billing/test numbers, verify real OTP delivery.
- [ ] **Deploy & Test `firestore.rules`** — Run `firebase deploy --only firestore:rules --dry-run` and `@firebase/rules-unit-testing` emulator tests (Firebase CLI is not installed on this PC yet).
- [ ] **Seed Production Collections** — Populate `products`, `offers`, `baskets`, and `employees` (with Auth custom claims `role: 'employee' | 'admin'`).
- [ ] **Server-Side Pricing & Total Calculation (Cloud Functions)** — Recompute `subtotalPaise`, `totalPaise`, `savedPaise`, and snapshot `unitPricePaise` strictly on the server so clients can never tamper with prices.
- [ ] **Server-Side Gemini AI Proxy (Cloud Functions)** — Move `GEMINI_API_KEY` completely off the Android APK behind an authenticated backend endpoint with rate limiting.
- [ ] **Server-Side Order / Receipt Persistence** — Store completed receipts permanently with unique payment reference constraints.
- [ ] **Role Assignment Admin Tooling** — Script/endpoint to provision and revoke employee accounts safely.

---

## 3. Employee Dashboard (Web / React)

*(None of the dashboard exists in this repository yet.)*

### Pending `[ ]`
- [ ] **Scaffold React Web App** (e.g., `dashboard/` hosted on Firebase Hosting) connected to the same Firebase project.
- [ ] **Employee Login (Role-Based Access)** — Block customer accounts; allow only `employee` / `admin` custom claims.
- [ ] **Live Pending Checkout Queue** — Real-time Firestore listener showing order ID, basket ID, customer phone, item count, and bill amount.
- [ ] **Basket Inspection: Approve / Reject with Remarks** — Show exact scanned list so staff physically verifies items; `Approve` unlocks QR on shopper's phone, `Reject` keeps QR hidden and returns order to `SHOPPING`.
- [ ] **UPI / Cash Payment Confirmation** — Staff checks store's real bank/UPI alert, then clicks `Confirm UPI Paid` or `Confirm Cash Paid`, logging `confirmedBy` UID in immutable `payments`.
- [ ] **Product, Barcode, Offer & Order History CRUD** — Add/edit catalog items, toggle discounts, and review completed/rejected bills & daily UPI vs. Cash totals.

---

## 4. AI Features & Safety Rules

### Completed `[x]`
- [x] **Live Gemini 3.5 Flash-Lite Integration** (`lib/ai_service.dart`) — Verified live against `generativelanguage.googleapis.com/v1beta`, with `gemini-3.8-flash` fallback and compact catalog prompt (`25s` timeout).
- [x] **Automatic Offer Recommendations & Competing-Brand Swaps** — Suggests top deals even on an empty basket; detects cheaper same-subcategory brands (e.g., `PureGuard Sanitizer ₹120` → `ShieldFresh 25% off ₹90`, `Vim` → `Pril`) with explicit **`Swap`** buttons (never auto-adds!).
- [x] **Budget-Aware AI Tuning** — Passes exact customer budget, remaining amount, and over-budget status to Gemini & fallback; refreshes automatically when budget changes.
- [x] **Graceful Offline Fallback & Grounded Ask AI** — Built-in smart engine takes over if offline/quota-hit/no-key so scanning and billing never stop.

### Partial `[~]`
- [~] **Price Grounding Guarantee** (`lib/ai_service.dart`) — System prompt restricts Gemini to catalog data and UI swap cards always render database prices; **still needs server-side proxy** so API key never ships in the APK.

### Pending `[ ]`
- [ ] **Sample Purchase History Dataset** — Create labelled synthetic order history for training/evaluating offer ranking.
- [ ] **Association-Rule Mining (Apriori / FP-Growth)** — Replace hardcoded `pairs` barcodes with real purchase-frequency ranking.
- [ ] **Staff Check Hints (Later)** — Flag unusual quantities or frequent item removals on the Employee Dashboard.

---

## 5. Hardware & Physical Basket Setup

### Completed `[x]`
- [x] **Software HID Keyboard-Wedge Support** — Ready for any Bluetooth/USB scanner that emits keystrokes + `Enter` (`lib/main.dart`).

### Pending `[ ]`
- [ ] **Purchase Bluetooth 2D Barcode Scanner** — Verify Android HID mode, auto-`Enter` suffix, rechargeable, compact, returnable.
- [ ] **Pair & Stress-Test Scanner with Android Phone** — Test auto-reconnect, rapid consecutive scans, and battery endurance.
- [ ] **Decide Camera Backup Entry Point** — Re-wire `lib/camera_scanner_sheet.dart` somewhere discreet (or remove `mobile_scanner` if strictly HID-only).
- [ ] **Mount Phone & Scanner on Prototype Basket** — Build secure holder + charging plan between shoppers.
- [ ] **Gather Packaged Sample Products** — Replace 6-digit demo codes with real EAN-13 barcodes for live demo.

---

## 6. Testing & QA Checklist

### Automated Tests
- [~] **3 Unit Tests Written** (`test/widget_test.dart`) — Covers `rupees()` Indian formatting, add/delete/swap/reset, and staff password QR gate. **Cannot execute locally** because Windows Smart App Control blocks `flutter_tester.exe`.
- [ ] **Widget & Integration Tests** — Add tests for OTP flow, budget dialog, product details sheet, idle logout, and checkout rejection.
- [ ] **GitHub Actions CI Workflow** — Run `flutter analyze`, `flutter test`, and `flutter build apk` automatically on Linux where `flutter_tester` isn't blocked.

### Manual Field Checklist (From README — Record Real Results + Screenshots)
- [ ] Valid and invalid OTP
- [ ] Known, unknown, and repeated barcodes
- [ ] Quantity changes and item removal produce the correct total
- [ ] Scanner or internet disconnects during shopping
- [ ] Offers shown are active and relevant to the cart
- [ ] Assistant refuses to invent products or prices
- [ ] UPI QR shows the exact approved amount *(test a real ₹1 payment to the demo UPI ID)*
- [ ] Rejected orders show no QR and cannot be marked paid
- [ ] Next shopper sees no earlier customer data *(verify idle auto-logout)*
- [ ] Two baskets in use at the same time
- [ ] Checkout time compared with a normal counter

---

## 7. Production Security, Release & Code Hygiene

### Completed `[x]`
- [x] **No Secrets Committed in Git** — Verified zero GitHub PATs or Gemini keys in repository files.
- [x] **`INTERNET` & `CAMERA` Permissions Configured** (`android/app/src/main/AndroidManifest.xml`), app label set to `SmartScan AI`.

### Partial `[~]`
- [~] **Static Analysis Clean** — `flutter analyze` reports **0 errors and 0 warnings** (10 `info` hints for Flutter 3.50's deprecated `package:flutter/material.dart` / `cupertino.dart` imports).

### Pending `[ ]`
- [ ] **Rotate Exposed Credentials** — Rotate the **GitHub PAT** and **Gemini API key** that were pasted in chat earlier.
- [ ] **Remove Client-Side `GEMINI_API_KEY` from Release APKs** — Route AI requests through Cloud Functions / backend.
- [ ] **Replace `com.example.smartscan_basket` Application ID** (`android/app/build.gradle.kts`, `MainActivity.kt`) with your real reverse-domain ID (e.g., `com.batch9.smartscan`).
- [ ] **Release Signing Keystore & ProGuard/R8** — Currently `release` signs with the **debug key** (`android/app/build.gradle.kts:34`); configure a private release keystore (never committed) + minify/shrink.
- [ ] **Production Build Flags** — Ship shopper APKs with `--dart-define=DEMO_STAFF_PANEL=false` and verified `--dart-define=MERCHANT_UPI_ID=...`.
- [ ] **Crash Reporting & Observability** — Integrate Firebase Crashlytics + structured audit logs.
- [ ] **Clean Up Poster / Branding Risk** — Confirm no unauthorized DMart logo or POS claim appears in slides/posters.
- [ ] **Migrate `material_ui` / `cupertino_ui` + `flutter_lints`** — Clear the 10 Flutter 3.50 deprecation `info` notices when stable.
- [ ] **Modularize `lib/main.dart` (2,055 lines)** — Optional maintainability refactor splitting Basket, Offers, Checkout, and dialogs into dedicated files.

---

## 8. Documentation & Repo Hygiene

### Completed `[x]`
- [x] Project plan PDF added (`docs/SmartScan_AI_Project_and_Development_Plan.pdf`).
- [x] Comprehensive `README.md` with architecture, data model, order states, roadmap, risks & team roles.
- [x] GitHub repository created and pushed cleanly (`main`).
- [x] Separate master audit checklist created (`CHECKLIST.md`).

### Partial `[~]`
- [~] **Sync `README.md` with Latest Decisions** — Still has a few stale sections mentioning *FastAPI + Supabase*, unchecked AI boxes, and *"Remaining Prototype Gaps: idle-timeout logout / camera backup"*.

### Pending `[ ]`
- [ ] **Refresh Screenshots in `screenshots/`** — Current 8 images predate the **Pure OLED `#000000` Dark Mode** and **Price-Only Basket Hero** updates.
- [ ] **Remove Stray/Old Build Artifacts Check** — Verify screenshots & README after final production demo.

---

## Recommended Next Order to Reach Production Grade

1. **Rotate credentials** (GitHub PAT + Gemini key) and decide on your final `applicationId`.
2. **Create Firebase project** (`asia-south1`), link `google-services.json`, enable Phone Auth OTP, deploy `firestore.rules`, and seed the 19 products.
3. **Move billing totals & Gemini proxy to Cloud Functions** (remove `GEMINI_API_KEY` from APK).
4. **Build the React Employee Dashboard** (staff login, live queue, Approve/Reject with remarks, UPI/Cash confirmation, product/offer CRUD) and build shopper APK with `DEMO_STAFF_PANEL=false`.
5. **Buy & test the Bluetooth 2D HID scanner**, decide whether to re-wire `camera_scanner_sheet.dart`, and run the 11-item field QA checklist with real screenshots.
6. **Add GitHub Actions CI**, configure release signing, refresh `README.md` screenshots, and run a real ₹1 UPI QR test before demo day!

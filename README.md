<p align="center">
  <img src="assets/logo.png" width="110" alt="SmartScan AI Logo" />
</p>

# SmartScan AI – Intelligent Retail Checkout

**SmartScan AI** is a smart-basket system for supermarkets. Each basket carries a mounted Android phone and a Bluetooth 2D barcode scanner. Customers scan items as they shop, view live prices, totals, savings, and relevant cart-based offers, and request checkout. An employee verifies the basket on a dashboard, after which the customer pays via **UPI QR** (from their own phone) or **cash at the counter**.

> **Batch 9** · Mentor: **Dr. Y. Murali Krishna**  
> **Project Plan Document:** [`docs/SmartScan_AI_Project_and_Development_Plan.pdf`](docs/SmartScan_AI_Project_and_Development_Plan.pdf) *(Plan dated 27 December 2026)*

### Team Members

> [!IMPORTANT]
> - **`N. Indhu Priya`**
> - **`K. Mohan Sriram Kunamsetty`**
> - **`P. Anil`**
> - **`P. Vamsi Krishna`**
> - **`G. Kiran`**
> - **`P. ABDUL MUKETH`**

---

## Table of Contents

1. [App Screenshots](#app-screenshots)
2. [Build Status](#build-status)
3. [How It Works](#how-it-works)
4. [Scope of Version 1](#scope-of-version-1)
5. [AI Features & Safety Rules](#ai-features--safety-rules)
6. [Hardware & Build Checklist](#hardware--build-checklist)
7. [Architecture & Technology Stack](#architecture--technology-stack)
8. [Data Model, Order States & REST APIs](#data-model-order-states--rest-apis)
9. [Gaps, Risks & Mitigations](#gaps-risks--mitigations)
10. [6-Week Development Roadmap](#6-week-development-roadmap)
11. [Team Responsibilities](#team-responsibilities)
12. [Testing Checklist](#testing-checklist)
13. [Next Steps](#next-steps)
14. [This Repository: Structure & Running Locally](#this-repository-structure--running-locally)

---

## App Screenshots

Captured live on a physical **Android 16 (V2318, API 36)** device running Flutter `3.50.4` with Impeller (Vulkan). The app automatically matches the phone's **Light** or **Dark** theme and supports instant one-tap toggling with smooth micro-animations.

### Light Mode (Porcelain White)

| Login (`OTP Soon`) | Basket + AI Swaps | Offers by Category | Staff Password Gate | Scannable UPI QR |
| :---: | :---: | :---: | :---: | :---: |
| <img src="screenshots/01_login_light.png" width="170" alt="Light mode login" /> | <img src="screenshots/02_basket_ai_light.png" width="170" alt="Light mode basket and AI" /> | <img src="screenshots/03_offers_light.png" width="170" alt="Light mode offers" /> | <img src="screenshots/04_checkout_verify_light.png" width="170" alt="Staff password verification" /> | <img src="screenshots/05_checkout_qr_light.png" width="170" alt="Verified UPI QR code" /> |

### Dark Mode (Obsidian + Reference Frosted `PillNav`)

| Login (`OTP Soon`) | Basket + AI Swaps | Offers by Category |
| :---: | :---: | :---: |
| <img src="screenshots/06_login_dark.png" width="190" alt="Dark mode login" /> | <img src="screenshots/07_basket_ai_dark.png" width="190" alt="Dark mode basket and AI" /> | <img src="screenshots/08_offers_dark.png" width="190" alt="Dark mode offers with fog navbar" /> |

---

## Build Status

Status from the **27 December 2026** plan, updated with **30 December 2026** repository progress:

| Part | Completed | Pending |
| :--- | :--- | :--- |
| **Basket app (Flutter)** | Adaptive **Light & Dark monochrome UI** (auto-matches mobile theme + instant rotating Sun/Moon toggle), custom **SmartScan AI logo & Android launcher icons**, silky 120 Hz micro-animations (`AnimatedRupees`, `FadeSlideIn`, `AnimatedSize`, smooth fog `PillNav`), phone login *(demo verification — SMS OTP pending)*, cart with qty & **one-tap/swipe delete**, 5-category offers browser, **staff password verification → scannable UPI QR code**, cash payment & digital receipt, **reset checkout**, **live Gemini 3.5 Flash-Lite basket recommendations + competing-brand swaps**, persistent scanner focus on Offers, verified on Android 16 (V2318). | Connect to FastAPI backend, **integrate real SMS OTP**, camera scan backup, production merchant UPI ID, idle auto-logout timer |
| **Backend (FastAPI)** *(not yet in this repo)* | Products, checkout, approve, reject, mark paid, UPI link. API flow tested | Customer OTP login, employee accounts and roles, move from SQLite to Supabase (PostgreSQL), public deployment |
| **Employee Dashboard** *(not yet in this repo)* | Queue, approve & reject, UPI or cash confirmation, products & offers, history (built in plain HTML/JS) | Test in a browser with staff; decide whether to migrate to React |
| **AI features** | **Live Gemini 3.5 Flash-Lite REST integration** (`gemini-3.8-flash` fallback + offline grounded smart engine), **automatic top-offer recommendations** on empty basket, competing-brand swap cards (e.g., PureGuard → ShieldFresh 25% off), inline Ask AI input, paired offers capped at 3 | Association-rule mining (Apriori / FP-Growth) from real purchase data, budget helper |
| **Hardware** | Scan field ready for a keyboard-mode (HID) scanner (`TextInputType.none` suppresses soft keyboard) | Buy & test Bluetooth 2D scanner, camera backup, basket phone holder |

> Note: This repository currently contains the **Flutter basket app**, screenshots, and the project plan PDF. The app is **not yet connected** to the backend and uses sample catalog data.

---

## How It Works

1. The customer picks up a basket with its attached mobile phone and barcode scanner.
2. The customer logs in on the basket mobile with their own mobile number and **OTP**.
3. The basket mobile connects to its paired Bluetooth scanner (staff pair them once; they reconnect automatically).
4. Each scan displays product details and price, and adds the item to the basket.
5. The app shows the running total, savings, and offers relevant to the current cart.
6. The customer requests checkout, and an employee physically checks the basket.
7. After approval, the basket mobile displays a **UPI QR code** containing the exact approved amount.
8. The customer scans and pays from their personal phone, or pays **cash** at the counter.
9. The employee confirms payment arrived. The app generates a digital receipt, logs out, and clears the cart for the next shopper.

---

## Scope of Version 1

| Build Now (v1 Prototype) | Leave for Later |
| :--- | :--- |
| One prototype basket with mobile & scanner | Many baskets and multiple stores |
| Login, scanning, cart, and billing | Payment gateway integration |
| Cart-based offers & shopping assistant | Camera-based product recognition |
| Employee approval dashboard | Weight-based basket check |
| UPI QR or cash, confirmed by the employee | Automatic payment verification |
| Digital receipt & automatic logout | Real POS and inventory integration |

---

## AI Features & Safety Rules

The core AI feature suggests **discounted items that pair well with what is already in the basket**.

| Feature | What Customer / Staff See | How It Works | Priority |
| :--- | :--- | :--- | :--- |
| **Cart-based offers** | e.g., Bread added → discount on jam appears | Backend finds active offers, then ranks them by items often bought together | **Must** |
| **Shopping assistant** | Answers queries like *"Is there a cheaper biscuit?"* | Language model answers using **only** the store's product data | **Should** |
| **Budget helper** | Warning near a set budget, with cheaper swaps | Fixed rules find cheaper swaps in the same category | **Could** |
| **Staff check hints** | Items the employee should inspect first | Flags unusual quantities or removals | **Later** |

**Non-negotiable rules:**
- **Prices and discounts always come from the database**, never from the language model.
- Start with simple pairing rules; then add **association-rule mining (Apriori or FP-Growth)** on sample purchase data (clearly labelled as sample data).
- Show **only 2–3 offers at a time**, and **never** add an item without explicit customer action.
- If AI is unavailable, **scanning and billing must still work**.

---

## Hardware & Build Checklist

The only item to purchase is the barcode scanner (assuming a spare Android phone and laptop are available).

| Item | Plan |
| :--- | :--- |
| **Bluetooth 2D barcode scanner** | **Buy** |
| Android phone and laptop | Reuse |
| Shopping basket, phone holder & charger | Reuse, and build a simple mount |
| Sample products | Reuse packaged items with barcodes |
| App, backend, database, dashboard & AI | Build |

**Before buying the scanner, verify that it:**
- Works with Android over Bluetooth in **HID (keyboard) mode**
- Automatically sends **`Enter`** after each scan
- Is rechargeable, compact enough for the basket, and returnable

### Component Checklists

**Basket App (Flutter)**
- [x] **2-step mobile number & 6-digit OTP login UI** *(resend timer, validation; ready for Firebase Phone Auth — test code `123456` until `google-services.json` is linked)*
- [x] **Scanner status badge + camera barcode backup** (`mobile_scanner` with torch toggle & viewfinder frame)
- [x] **Product details modal sheet** (tap any item in Basket, Offers, or AI picks for brand, unit, barcode, MRP, description, cheaper competing brands, qty & delete)
- [x] Cart with quantity change, **one-tap trash & swipe-to-delete removal**, **`OrderLine` price snapshots**, total and savings
- [x] **Offers screen with 5 category filter pills**, paired offers, **live Gemini 3.5 Flash-Lite recommendations + competing-brand swaps**, Ask AI, and **Budget Helper** (limits + progress bar + alerts)
- [x] Checkout request, **`REJECTED` state with staff remarks (hides QR)**, **Reset Checkout**, and **separated Customer vs. Demo Staff Console** (`--dart-define=DEMO_STAFF_PANEL=false` for production)
- [x] **Scannable UPI QR code** (`qr_flutter`) with configurable `--dart-define=MERCHANT_UPI_ID=...` and cash payment flow
- [x] **Digital receipt, receipt history + Copy Receipt, 2-min idle-timeout auto-logout** (15s warning), logout & cart clearing

**Backend & Database (Firebase: Auth + Cloud Firestore)**
- [x] Production **`firestore.rules`** authored (RBAC custom claims, order state-machine rules, immutable `unitPricePaise` & audit logs, default deny)
- [x] **`firebase/SETUP.md`** setup guide created
- [ ] Link live Firebase project (`google-services.json` / `firebase_options.dart`) & enable Phone Auth SMS OTP
- [ ] Deploy Cloud Functions server-side total calculation & Gemini API proxy
- [ ] Seed `products`, `offers`, `baskets`, and `employees` collections in Firestore

**Employee Dashboard (HTML/JS → React)**
- [ ] Employee login
- [ ] Pending checkout list and basket details
- [ ] Approve or reject with remarks
- [ ] Confirm UPI or cash payment
- [ ] Add and edit products, barcodes, prices, and offers

**AI Features**
- [ ] Sample purchase data
- [ ] Offer ranking for the current cart
- [ ] Assistant that answers only from product data
- [ ] Budget warnings and cheaper swaps

> **Recommended build order:** database → barcode lookup → scanner & cart → checkout & dashboard → payment screen → AI.  
> Use ready-made libraries for QR display and camera scanning. Check free-tier limits first for SMS OTP, hosting, and LLM APIs.

---

## Architecture & Technology Stack

Both the basket app and the employee dashboard talk to a **single backend**. Only the backend reads prices, calculates bills, and selects offers.

```mermaid
flowchart LR
  Scanner["Bluetooth 2D Scanner<br/>(HID + Enter)"] --> App["Basket App<br/>(Flutter / Android)"]
  App <--> API["Backend API<br/>(Python + FastAPI)"]
  Dash["Employee Dashboard<br/>(HTML/JS or React)"] <--> API
  API <--> DB[("PostgreSQL<br/>(Supabase)")]
  API <--> AI["AI Layer<br/>(Offer Ranking + LLM API)"]
  API --> UPI["Store UPI QR<br/>(No Gateway)"]
```

| Layer | Technology | Notes |
| :--- | :--- | :--- |
| **Basket hardware** | Existing Android phone, Bluetooth 2D scanner (to buy), simple holder | Charge between shoppers |
| **Basket app** | Flutter (Android) | Screen pinned to this app; scanner input arrives as keyboard text |
| **Backend** | Python with FastAPI | Owns all business rules, pricing, billing, and offers |
| **Database** | PostgreSQL hosted on Supabase | Single database source of truth |
| **AI** | Offer ranking in Python; LLM API for assistant | API keys stay strictly on the backend |
| **Dashboard** | Plain HTML/JS *(v1)* / React *(planned)* | Employee login with role-based access |
| **Payment** | UPI QR generated from the store's UPI ID | No payment gateway; cash also accepted |

---

## Data Model, Order States & REST APIs

### Core Tables
`customers`, `baskets`, `products`, `offers`, `orders`, `order_items`, `payments`, `employees`, `verifications`

Each payment records the **method** (`UPI` or `cash`) and the **employee who confirmed it**.

**Schema rules:**
- Treat an order in `SHOPPING` status as the cart (**no separate `cart` table**).
- Store all money as **whole paise** (`int`) to prevent floating-point rounding errors.
- Snapshot `unit_price` on each `order_items` row so future price edits never alter historical bills.
- Enforce **unique constraints** on `barcodes` and payment references.

### Order State Machine

```mermaid
stateDiagram-v2
  [*] --> CREATED
  CREATED --> SHOPPING
  SHOPPING --> CHECKOUT_REQUESTED
  CHECKOUT_REQUESTED --> PENDING_VERIFICATION
  PENDING_VERIFICATION --> APPROVED
  PENDING_VERIFICATION --> REJECTED
  REJECTED --> SHOPPING : correction
  APPROVED --> PAYMENT_PENDING
  PAYMENT_PENDING --> PAID
  PAID --> COMPLETED
  CREATED --> CANCELLED
  SHOPPING --> CANCELLED
  CHECKOUT_REQUESTED --> CANCELLED
  PENDING_VERIFICATION --> CANCELLED
  APPROVED --> CANCELLED
  PAYMENT_PENDING --> CANCELLED
  COMPLETED --> [*]
  CANCELLED --> [*]
```

### Planned REST API Endpoints

| Area | Endpoints |
| :--- | :--- |
| **Login** | `POST /auth/send-otp`, `POST /auth/verify-otp`, `POST /auth/logout` |
| **Products** | `GET /products/{barcode}` |
| **Cart** | `POST /cart/items`, `GET /cart/{cart_id}`, `PATCH /cart/items/{item_id}`, `DELETE /cart/items/{item_id}` |
| **AI** | `GET /cart/{cart_id}/offers`, `POST /assistant/ask` |
| **Checkout** | `POST /orders/checkout` |
| **Employee** | `GET /employee/orders`, `POST` approve / reject / mark-paid, `POST` & `PATCH` for products and offers |
| **Payment** | `GET /orders/{id}/upi-qr` |
| **Receipt** | `GET /orders/{id}/receipt` |

**Authorization rule:** Every customer request must verify the order belongs to the logged-in customer. Employee routes must require an employee role.

---

## Gaps, Risks & Mitigations

| Gap or Risk | Why It Matters | Mitigation |
| :--- | :--- | :--- |
| UPI QR without a gateway cannot auto-confirm payment | Customer could show a fake success screen | Employee checks store's UPI app or bank alert before marking paid |
| UPI apps may restrict QR payments to personal IDs | Demo payment could fail | Test early with a small amount; use a merchant UPI ID for real stores |
| Basket mobile is shared across shoppers | Next shopper could see prior user's data | Auto-logout after payment or idle timeout; store nothing on the device |
| Basket phone or scanner damaged, stolen, or dead | Basket stops working | Secure mount, basket ID, charging dock/point |
| Real SMS OTP requires provider & registration | Can delay login implementation | Use test numbers during prototyping |
| Scanner may misbehave with the phone | Scanning is the core demo | Test HID keyboard mode early; keep camera scanning as backup |
| LLM assistant may hallucinate prices or facts | Misleads customers | Ground answers strictly in product DB and display DB prices |
| Unscanned items in the basket | Primary theft & error risk | Staff verify count & contents and log mismatches |
| Poster uses DMart's logo and POS claim | Implies an unauthorized partnership | Remove unless written permission is obtained |

---

## 6-Week Development Roadmap

| Week | Work | Done When |
| :---: | :--- | :--- |
| **1** | Finalise scope, set up repository, database & screen designs; buy scanner and set up an existing phone | Everyone can run the project |
| **2** | Product & offer data, barcode lookup, test login | A barcode returns the right product |
| **3** | Scanner input and live cart on the basket app | Scanning updates the total correctly |
| **4** | Checkout, employee dashboard, UPI QR & cash confirmation | An order goes from scan to paid |
| **5** | Cart-based offers, then shopping assistant | Offers match the cart and prices are correct |
| **6** | Testing, bug fixes, report, slides & demo | A full purchase runs on the prototype basket |

---

## Team Responsibilities

| Member | Responsibility | First Task |
| :--- | :--- | :--- |
| **Sri Ram** | Backend, database, billing, AI features, coordination | Database schema & product lookup API |
| **Anil** | Scanner, basket hardware & technical testing | Test the scanner with the Android phone |
| **Indhu** | Flutter basket app | Login, scan, cart & offer screens |
| **Vamsi** | Employee dashboard | Pending orders, approval & mark-paid screens |
| **Kiran** | Report & documentation | Architecture & database diagrams |
| **Abdul** | Research & testing records | Test-case sheet & sample purchase data |

---

## Testing Checklist

- [ ] Valid and invalid OTP
- [ ] Known, unknown, and repeated barcodes
- [ ] Quantity changes and item removal produce the correct total
- [ ] Scanner or internet disconnects during shopping
- [ ] Offers shown are active and relevant to the cart
- [ ] Assistant refuses to invent products or prices
- [ ] UPI QR shows the exact approved amount
- [ ] Rejected orders show no QR and cannot be marked paid
- [ ] Next shopper sees no earlier customer data
- [ ] Two baskets in use at the same time
- [ ] Checkout time compared with a normal counter

*Record only real results, with screenshots.*

---

## Next Steps

1. Confirm the submission deadline and review dates with **Dr. Y. Murali Krishna**.
2. Buy one Bluetooth 2D HID scanner and mount an existing Android phone to a basket.
3. ~~Create the GitHub repository~~ *(Done!)* and set up the Supabase PostgreSQL database tables.
4. Build the barcode lookup API with 20 sample products and a few offers.
5. Test a small UPI QR payment to the UPI ID planned for the demo.

---

## This Repository: Structure & Running Locally

### Project Structure

```text
lib/
├── main.dart                  # App root, navigation, Basket, Budget, Offers, Checkout, QR & Idle Logout
├── login_view.dart            # 2-step Phone + 6-digit OTP verification (Firebase Phone Auth ready)
├── ai_service.dart            # Gemini 3.5 Flash-Lite REST client + grounded on-device fallback
├── camera_scanner_sheet.dart  # Camera barcode scan backup (mobile_scanner + torch)
├── product_detail_sheet.dart  # Product details modal sheet + competing-brand swaps
├── store.dart                 # 19-item catalog, OrderLine snapshots, ReceiptRecord, Cart & Budget state
└── glass.dart                 # Adaptive Light/Dark palette, static studio canvas, PillNav & micro-animations
firebase/
└── SETUP.md                   # Step-by-step Firebase Auth + Firestore deployment guide
firestore.rules                # Production RBAC & order state-machine Firestore Security Rules
assets/
└── logo.png                   # SmartScan AI monochrome brand icon (also installed in Android mipmaps)
docs/
└── SmartScan_AI_Project_and_Development_Plan.pdf
screenshots/                   # Real Light & Dark captures from Android 16 (V2318)
test/
└── widget_test.dart           # Unit tests for paise formatting, delete, AI swaps & staff QR gate
android/                       # Android runner configuration (CAMERA + INTERNET permissions)
```

### Sample Catalog (Prototype Data — 5 Categories)

Includes competing brands in **Personal Care** (`sanitizer`) and **Household** (`dishwash`) to demonstrate AI brand-swap savings alerts:

| Category | Barcode | Brand & Product | Price | Discount |
| :--- | :--- | :--- | ---: | :--- |
| Bakery | `890100` | Harvest Gold Bread · 400 g | ₹40.00 | — |
| Bakery | `890105` | Britannia Brown Bread · 400 g | ₹50.00 | 24% off |
| Bakery | `890101` | Kissan Mixed Fruit Jam · 500 g | ₹90.00 | 15% off |
| Bakery | `890106` | Quaker Rolled Oats · 500 g | ₹120.00 | 10% off |
| Dairy & Drinks | `890102` | Amul Milk · 500 ml | ₹30.00 | — |
| Dairy & Drinks | `890103` | Tata Tea Powder · 250 g | ₹140.00 | 10% off |
| Dairy & Drinks | `890107` | Nescafé Instant Coffee · 100 g | ₹180.00 | 15% off |
| Dairy & Drinks | `890108` | Epigamia Greek Yogurt · 90 g | ₹60.00 | 12% off |
| Personal Care | `890200` | PureGuard Hand Sanitizer · 200 ml | ₹120.00 | — *(triggers swaps)* |
| Personal Care | `890201` | ShieldFresh Hand Sanitizer · 200 ml | ₹120.00 | 25% off *(₹90.00)* |
| Personal Care | `890202` | CleanDrop Hand Sanitizer · 200 ml | ₹110.00 | 15% off *(₹93.50)* |
| Personal Care | `890203` | Medimix Herbal Soap Pack · 3×125 g | ₹135.00 | 20% off |
| Personal Care | `890204` | Sensodyne Toothpaste · 100 g | ₹150.00 | 10% off |
| Snacks | `890104` | Britannia Butter Biscuits · 150 g | ₹20.00 | 5% off |
| Snacks | `890300` | Oreo Cream Cookies · 120 g | ₹40.00 | 15% off |
| Snacks | `890301` | Happilo Roasted Almonds · 200 g | ₹260.00 | 20% off |
| Household | `890400` | Vim Dishwash Gel · 500 ml | ₹120.00 | — *(triggers swap)* |
| Household | `890401` | Pril Dishwash Gel · 500 ml | ₹120.00 | 18% off *(₹98.40)* |
| Household | `890402` | Surf Excel Liquid Detergent · 1 L | ₹240.00 | 12% off |

> Demo credentials: **Phone login** accepts any 10-digit number (SMS OTP integration marked as pending). **Staff verification password:** `1234`. **UPI ID:** `smartscan@upi` (placeholder).

### Gemini AI Integration

The Basket screen runs **SmartScan AI**, which **automatically recommends the best products based on active offers** even on an empty basket, and dynamically analyzes every scanned item for competing-brand savings:
- **Live Gemini (`gemini-3.5-flash-lite`, fallback `gemini-3.8-flash`):** Pass your key at build/run time (never commit API keys to git):
  ```bash
  flutter run --dart-define=GEMINI_API_KEY=your_gemini_api_key
  ```
  You can also tap the lock/shield icon on the **SmartScan AI** card in the app to enter a temporary **session-only** key.
- **Offline / No-Key Fallback:** Uses the built-in grounded smart engine to surface top category deals and competing-brand swaps (e.g., scanning `PureGuard Sanitizer` suggests `ShieldFresh` at 25% off to save ₹30.00) so shopping and billing always work.

### Prerequisites & Running

- Flutter SDK `3.27+` *(verified on Flutter `3.50.4`, Dart `3.14.4`)*
- Android Studio with Android SDK, Platform-Tools & NDK

```bash
flutter pub get
flutter test
flutter devices
flutter run
```

### Remaining Prototype Gaps

- Connect Flutter app to the FastAPI backend + Supabase PostgreSQL (backend owns pricing & order state).
- Replace placeholder 10-digit phone login with real **SMS OTP** verification.
- Replace hardcoded staff verification PIN (`1234`) with role-based employee authentication on the backend.
- Add automatic idle-timeout logout for shared basket phones.
- Add camera barcode scanning backup alongside the Bluetooth HID scanner.

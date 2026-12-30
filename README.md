# SmartScan AI – Intelligent Retail Checkout

A Flutter smart shopping basket app designed for retail carts and kiosks paired with an HID barcode scanner. Customers scan items in real time, see instant totals and savings, unlock paired-item offers, and lock their basket for staff verification at checkout.

## Screenshots

| Empty Basket | Scanned Items & Savings | Paired Offers | Checkout | Waiting for Staff |
| :---: | :---: | :---: | :---: | :---: |
| <img src="screenshots/01_basket_empty.png" width="200" alt="Empty basket screen" /> | <img src="screenshots/02_basket_items.png" width="200" alt="Basket with scanned items and savings" /> | <img src="screenshots/03_offers.png" width="200" alt="Paired offers screen" /> | <img src="screenshots/04_checkout.png" width="200" alt="Checkout screen" /> | <img src="screenshots/05_checkout_locked.png" width="200" alt="Checkout locked waiting for staff" /> |

## Features

- **HID barcode scanner ready:** Keyboard-wedge scanners type directly into the scan field and send `Enter` (`keyboardType: TextInputType.none` suppresses the on-screen soft keyboard while accepting hardware scans).
- **Accurate money math:** Prices and totals are stored in integer **paise** to avoid floating-point rounding errors, displayed in INR (`₹`).
- **Real-time basket management:** Add or decrement item quantities with instant subtotal, item count, and savings updates.
- **Smart paired-item offers:** Automatically recommends discounted companion products based on what's currently in the basket.
- **Staff verification lock:** Requesting checkout locks the basket against further edits until cancelled or cleared by staff.
- **"Ink orchid" glassmorphism UI:** Custom frosted `Glass` panels over an `Aurora` ambient gradient and sliding `PillNav` bottom navigation bar, rendered via Flutter Impeller.

## Sample Catalog

Until connected to a live backend, the app uses a built-in sample catalog:

| Barcode | Product | Price | Discount | Pairs With |
| :--- | :--- | ---: | ---: | :--- |
| `890100` | Bread | ₹40.00 | — | — |
| `890101` | Mixed fruit jam | ₹90.00 | 15% off | Bread (`890100`) |
| `890102` | Milk 500 ml | ₹30.00 | — | — |
| `890103` | Tea powder 250 g | ₹140.00 | 10% off | Milk 500 ml (`890102`) |
| `890104` | Biscuits | ₹20.00 | 5% off | Milk 500 ml (`890102`) |

> Note: Prices and products are sample data. Use the on-screen **Sample scan** buttons or type any barcode above + `Enter` to test.

## Project Structure

```text
lib/
├── main.dart     # App entry point, navigation shell, Basket/Offers/Checkout views
├── store.dart    # Product model, sample catalog, paise formatting, Cart state
└── glass.dart    # "Ink orchid" color palette and Glass, Aurora, PillNav widgets
screenshots/      # Real device captures from Android 16 (V2318)
android/          # Android runner configuration
```

## Getting Started

### Prerequisites
- Flutter SDK `3.27+` (built & tested with Flutter `3.50.4`, Dart `3.14.4`)
- Android Studio with Android SDK & Platform-Tools (for Android devices)

### Run on a Device
```bash
flutter pub get
flutter devices
flutter run
```

If setting up from scratch without the `android/` directory:
```bash
flutter create . --platforms=android
flutter run
```

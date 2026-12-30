# Firebase Setup Guide — SmartScan AI

This app is architected to connect directly to **Firebase** (**Phone Auth OTP + Cloud Firestore + Cloud Functions**).

## 1. Create Your Firebase Project
1. Open [Firebase Console](https://console.firebase.google.com/) and create project **`smartscan-ai`**.
2. Enable **Authentication → Sign-in method → Phone**.
   - Add test phone numbers (e.g. `+91 9876543210` → `123456`) for development without SMS charges.
3. Enable **Cloud Firestore Database** in **Production mode** (select region `asia-south1` Mumbai for lowest latency in India).

## 2. Connect the Flutter Android App
1. Install FlutterFire CLI:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=<your-firebase-project-id>
   ```
2. Add your Android app SHA-1 / SHA-256 fingerprint (required for real SMS OTP):
   ```bash
   cd android && ./gradlew signingReport
   ```
   Paste the SHA-1 & SHA-256 into **Firebase Console → Project Settings → Your Android App**.
3. Deploy the included security rules:
   ```bash
   npx -y firebase-tools@latest deploy --only firestore:rules --project=<your-firebase-project-id>
   ```

## 3. Production Build Flags
When the **Employee Dashboard** is connected, build the customer basket app with staff controls **disabled** and your verified merchant UPI ID:

```bash
flutter build apk --release \
  --dart-define=DEMO_STAFF_PANEL=false \
  --dart-define=MERCHANT_UPI_ID=yourstore@okbank
```

> **Important Security Note:** Move Gemini API calls behind a **Firebase Cloud Function** (or FastAPI proxy) before shipping to stores so `GEMINI_API_KEY` is never embedded inside the APK.

## 4. Firestore Collections (Matches `firestore.rules`)
- `products/{barcode}` — Catalog (integer `pricePaise`, `off`, `brand`, `category`, `subcategory`)
- `offers/{offerId}` — Active promotional rules
- `baskets/{basketId}` — Registered basket devices
- `orders/{orderId}` + `items/{itemId}` — Order state machine (`CREATED → SHOPPING → CHECKOUT_REQUESTED → PENDING_VERIFICATION → APPROVED/REJECTED → PAYMENT_PENDING → PAID → COMPLETED`)
- `payments/{paymentId}` — Immutable payment confirmations (`UPI` / `Cash`, `confirmedBy`)
- `verifications/{verificationId}` — Immutable staff inspection logs
- `employees/{uid}` & `customers/{uid}` — Role-based profiles (`role: 'employee' | 'admin'` custom claim)

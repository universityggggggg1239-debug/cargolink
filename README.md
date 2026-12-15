# CargoLink: AI-Powered Cargo Delivery Platform

Final-year project, Department of Computer Science, LCWU (Govt. Islamia Graduate College (W), Cooper Road, Lahore).
Team: Areej Fatima, Saliha Shahid, Ayesha Shahid, Azka Toufique. Supervisor: Ms. Samrah Mukhtar.

## Project layout

```
packages/core/     Shared Dart code: theme, widgets, models, pricing / helper / QR rules (+ unit tests)
apps/mobile/       One Android app for Customers, Drivers and Helpers (role chosen at sign-up)
apps/admin_web/    Admin Dashboard (Flutter Web)
firebase/          Firestore security rules and indexes
firebase.json      Firebase CLI config (rules, hosting for the admin site, local emulators)
```

## Current status

| Part | Status |
|---|---|
| Theme (navy `#0F2340` + orange `#FF8A00`), logo, shared widgets | Done |
| Pricing engine, vehicle choice, helper rule, QR payload + unit tests | Done |
| Mobile: Login, Sign-up (role toggle), Customer home, Book a Shipment (live price), Driver home | Done, using demo data |
| Admin web: Dashboard, Requests (approve/reject, Saver/Express), Drivers (verify), Pricing editor | Done, using demo data |
| Firestore rules + indexes | Written |
| Firebase Auth / Firestore connection | Next (week 2–5) |
| Maps + distance (OpenStreetMap, OSRM), live tracking | Week 3–4, 8 |
| QR generate / scan | Week 7 |
| Chat + translation (Gemini via Firebase AI Logic), voice notes | Week 9–10 |
| AR measurement (ARCore) | Week 11 |

## Free services used (no credit card)

| Need | Service |
|---|---|
| Login, database | Firebase Auth + Cloud Firestore (Spark plan) |
| Photos, voice notes | Cloudinary free tier (unsigned upload preset) |
| Maps, address search, road distance | flutter_map + OpenStreetMap, Nominatim, OSRM |
| Chat translation (6 languages) | Gemini through Firebase AI Logic (`firebase_ai`), free tier |
| Voice → text | `speech_to_text` (on-device) |
| QR | `qr_flutter`, `mobile_scanner` |
| AR | ARCore through `ar_flutter_plugin_plus` |
| Admin website hosting | Firebase Hosting |

## Setup (each team member, once)

1. Install **Flutter** (stable): https://docs.flutter.dev/get-started/install/windows
   Unzip it to `C:\flutter` and add `C:\flutter\bin` to the user PATH.
2. Install **Android Studio**. In it, install the Android SDK, the command-line tools and an emulator.
   Then run `flutter doctor --android-licenses` and `flutter doctor` until everything is ✓.
3. Install **Chrome** (for the admin dashboard).
4. Generate the platform folders. They are not in the repo because they are created by Flutter:

   ```powershell
   cd apps\mobile
   flutter create --platforms=android --org com.cargolink --project-name cargolink_mobile .
   flutter pub get

   cd ..\admin_web
   flutter create --platforms=web --project-name cargolink_admin .
   flutter pub get

   cd ..\..\packages\core
   flutter pub get
   ```

   `flutter create` does not replace existing files, so `lib/` and `test/` stay as they are.

## Run

```powershell
# Unit tests for the price formula and rules
cd packages\core;   flutter test

# Mobile app (phone connected with USB debugging, or an emulator)
cd apps\mobile;     flutter run

# Admin dashboard in Chrome
cd apps\admin_web;  flutter run -d chrome
```

Demo login (until Firebase is connected): any email and a password of 6+ characters opens the **customer** app.
An email that contains `driver` (e.g. `driver@test.com`) opens the **driver** app.

## Connecting Firebase (week 2)

1. https://console.firebase.google.com → **Add project** "cargolink" (keep the free Spark plan).
2. Enable **Authentication** → Email/Password and Google. Add test phone numbers under Phone if you want to demo OTP.
3. Create a **Firestore** database (region: asia-south1).
4. `npm install -g firebase-tools`, then `firebase login`, and `dart pub global activate flutterfire_cli`.
5. In `apps/mobile` and in `apps/admin_web` run `flutterfire configure` (pick the cargolink project).
6. From the repo root: `firebase deploy --only firestore` (uploads the rules and indexes).
7. Make the first admin by hand: in Firestore, set `users/{yourUid}.role = "admin"`.
8. Chat translation: Firebase console → **Build → AI Logic → Get started** → choose the **Gemini Developer API**.

## Photo uploads: CNIC and licence (Cloudinary, once)

1. Make a free account at https://cloudinary.com and copy the **Cloud name** from the dashboard.
2. **Settings → Upload → Upload presets → Add upload preset**: Signing mode **Unsigned**, folder `cargolink`.
   Leave "Use filename" off, so every photo gets a random name that cannot be guessed. Save, and copy the preset name.
3. Put both values in `packages/data/lib/src/upload_service.dart` (`cloudName`, `uploadPreset`).

The photo links are stored only on the user's own profile (`users/{uid}`), which only that user and the admin can read.
Once the admin verifies someone, the Firestore rules stop them changing their CNIC or licence photo.

## AR measurement (ARCore)

On the booking form, **Scan with AR** opens the camera. For length, width and height the customer taps
two points (one at each end of the edge), and the app works out the distance in centimetres. **Use this size**
fills in the item's L × W × H, which the customer can still correct by hand. Items measured this way are
saved with `measuredByAR: true` and show "(AR)" in the admin Requests card.

- Needs an Android phone that supports ARCore, with **Google Play Services for AR** installed (the app asks for it).
  On other phones the screen explains this and the customer types the size instead.
- Point the camera at the floor and move the phone slowly until dots appear before tapping.
  Expect a few cm of error.
- We use `ar_flutter_plugin_plus` because `ar_flutter_plugin_2` needs an older `geolocator` than live tracking.
  It asks Gradle for Java 17 exactly; `apps/mobile/android/build.gradle.kts` lets it use the JDK that runs Gradle.
  Flutter warns that the plugin still applies the Kotlin Gradle plugin, which is a warning only for now.

## Price formula

```
chargeable kg = max(real kg, L × W × H (cm) ÷ 5000)
express = (base fare + km × per-km + chargeable kg × per-kg + helpers × helper fee) × 1.15 if inter-city
saver   = express × (0.45 + 0.55 × share of vehicle used)
helpers: < 40 kg → 0, ≤ 150 → 1, ≤ 400 → 2, more → 3
```

Example from the mockup: a sofa (120 × 80 × 70 cm, 60 kg) going 12 km in Lahore goes on a Loader Rickshaw with 1 helper,
**Express PKR 5,100 / Saver PKR 3,050**. The admin can change every rate on the Pricing page.

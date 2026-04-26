# SnackyMap

SnackyMap is a Firebase-backed vendor discovery app with:

- **Consumer mobile app** (Flutter) for browsing vendors on list/map.
- **Admin mobile app** (Flutter, separate Android flavor) for vendor management (add/edit, photo upload, location pick).
- **Admin web panel** (React + Vite) for vendor management.

Repo structure:

- `mobile/` - Flutter application (consumer + admin flavors)
- `admin/` - Web admin panel (React + TypeScript + Vite)
- `functions/` - Firebase Cloud Functions (vendor sync)
- `firestore.rules` - Firestore security rules

## Prerequisites

- Flutter SDK (see `mobile/pubspec.yaml` for Dart version)
- Node.js (for `admin/` and `functions/`)
- Firebase project set up (Auth + Firestore)
- Google Maps API key (for Flutter maps)
- Cloudinary account (used for vendor photo uploads)

## Firebase setup

This repo uses Firebase for:

- **Auth** (admin login)
- **Firestore** (`vendors` collection)
- **Cloud Functions** (optional vendor sync)

### Android google-services.json (flavors)

The Flutter Android app uses flavors:

- **consumer**: `com.snackymap.app`
- **admin**: `com.snackymap.admin`

Place the correct Firebase config files:

- `mobile/android/app/src/consumer/google-services.json`
- `mobile/android/app/src/admin/google-services.json`

## Cloudinary (photo uploads)

Firebase Storage is not used for photo uploads. Vendor photos are uploaded to **Cloudinary** and the returned URL is stored in Firestore under `vendors.photoUrl`.

Cloudinary settings used in this repo:

- **Cloud name**: `dazlxejlq`
- **Unsigned upload preset**: `SnackyMap_Vendor_Unsigned`

## Mobile (Flutter)

### Install deps

```bash
cd mobile
flutter pub get
```

### Run Consumer app

```bash
flutter run --flavor consumer -t lib/main.dart
```

### Run Admin app (Cloudinary configured via dart-define)

```bash
flutter run --flavor admin -t lib/main_admin.dart \
  --dart-define=CLOUDINARY_CLOUD_NAME=dazlxejlq \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=SnackyMap_Vendor_Unsigned
```

### Build debug APKs

Consumer:

```bash
flutter build apk --debug --flavor consumer -t lib/main.dart
```

Admin:

```bash
flutter build apk --debug --flavor admin -t lib/main_admin.dart \
  --dart-define=CLOUDINARY_CLOUD_NAME=dazlxejlq \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=SnackyMap_Vendor_Unsigned
```

APK outputs:

- `mobile/build/app/outputs/flutter-apk/app-consumer-debug.apk`
- `mobile/build/app/outputs/flutter-apk/app-admin-debug.apk`

### Google Maps API key

Make sure your Android `AndroidManifest.xml` has the correct `com.google.android.geo.API_KEY` value configured (commonly via `local.properties` / Gradle). If maps render blank, the API key or restrictions are usually the cause.

## Web Admin (React + Vite)

### Install deps & run

```bash
cd admin
npm install
npm run dev
```

### Environment variables

Create `admin/.env.local` (not committed) with:

```bash
VITE_FIREBASE_API_KEY=...
VITE_FIREBASE_AUTH_DOMAIN=...
VITE_FIREBASE_PROJECT_ID=...
VITE_FIREBASE_STORAGE_BUCKET=...
VITE_FIREBASE_MESSAGING_SENDER_ID=...
VITE_FIREBASE_APP_ID=...

VITE_CLOUDINARY_CLOUD_NAME=dazlxejlq
VITE_CLOUDINARY_UPLOAD_PRESET=SnackyMap_Vendor_Unsigned
```

Note: Firebase Storage bucket is still part of Firebase config, but photo uploads are done via Cloudinary.

## Firestore data model (vendors)

Firestore collection: `vendors`

Common fields:

- `name` (string)
- `category` (string)
- `phone` (string)
- `lat` (number)
- `lng` (number)
- `location` (GeoPoint)
- `addressText` (string | null)
- `openingHours` (string | null)
- `photoUrl` (string | null)
- `isActive` (bool)
- `verified` (bool)
- `createdAt` (timestamp)
- `updatedAt` (timestamp)

## Functions (optional)

```bash
cd functions
npm install
npm run build
```

Deploy via Firebase CLI if needed.

## Notes

- Emulator GPS location can affect distance-based vendor filtering. If the list looks empty, set emulator location close to your vendor coordinates or disable distance filtering in admin views.

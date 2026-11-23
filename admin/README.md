# Genga admin

A private dashboard of anonymous usage across Genga devices. Each phone that
has "Anonymous analytics" turned on sends one snapshot of counts a day to
`usage/{uid}` in Firestore (see `lib/core/services/usage_report_service.dart`).
This app only reads those snapshots, using Firestore aggregate queries.

## Run locally with demo data

Needs Node 22+ and Java 21+ (`brew install openjdk@21`).

```bash
npm install
npm run emulators   # Auth + Firestore emulators, leave running
npm run seed        # 640 made-up devices, admin@genga.test as admin
npm run dev         # http://localhost:3000
```

`.env.development` (emulator placeholders, no secrets) points the app at the emulators, and "Continue
with Google" signs in as the seeded admin.

## Run against the real project

1. Register a web app in Firebase console > Project settings, and copy its
   config into `.env.local` (see `.env.example`).
2. Enable Google as a sign-in provider in Firebase Authentication.
3. Deploy the rules: `firebase deploy --only firestore:rules` from the repo root.
4. Create the document `config/admins` with a field `emails` (array) holding
   the Google accounts allowed in.

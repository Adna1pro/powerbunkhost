# Powerbunk – release checklist (Android)

Never commit `env.json`, `android/key.properties`, any `.jks`, or
`google-services.json`. Share them privately. Check that the root
`.gitignore` lists `env.json` and `android/app/google-services.json`.

## 1. One-time setup

1. **env.json** (project root, next to pubspec.yaml). Copy `env.example.json`
   and fill in real values. `OCM_API_KEY` turns on live Open Charge Map
   results for areas outside the stations file.
   The app only gets these values when it is started with them: pick
   **Powerbunk** next to Android Studio's Run button, or run
   `flutter run --dart-define-from-file=env.json`.
2. **Firebase console → Authentication → Sign-in method**: Anonymous ON,
   Google ON.
3. **Firestore rules**: Firebase console → Firestore → database `powerbunk`
   → Rules → paste `firestore.rules` → Publish.
   (Or: `firebase deploy --only firestore:rules`.)
4. **Upload key** (once; keep the .jks and passwords safe, losing them
   means you cannot update the app):
   ```
   keytool -genkey -v -keystore ~/powerbunk-upload.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```
   Then create `android/key.properties`:
   ```
   storePassword=…
   keyPassword=…
   keyAlias=upload
   storeFile=/Users/<you>/powerbunk-upload.jks
   ```
5. **SHA-1 fingerprints.** Release builds are signed with a different key,
   so Google Sign-In and the Maps/Places/Routes key need its SHA-1 too:
   ```
   keytool -list -v -keystore ~/powerbunk-upload.jks -alias upload
   ```
   - Firebase console → Project settings → Android app → Add fingerprint
     (upload key SHA-1). After the first Play upload, also add the
     **App signing key** SHA-1 from Play Console → Setup → App signing.
     Download the new `google-services.json` into `android/app/`.
   - Google Cloud console → Credentials → your Maps key → Android apps:
     add `com.powerbunk.app` with both SHA-1s.
   - In `env.json`, set `ANDROID_SHA1` to the SHA-1 of the build you run.

6. **Google Cloud → APIs enabled on the Maps key:** Maps SDK for Android,
   Places API (New), Routes API, Geocoding API. The app uses:
   - Places Autocomplete + Text Search: smart search ("chargers near Adyar").
   - Places Text Search with EV data: Google's charging stations and live
     "2 of 4 free" where Google has it. Billed as *Text Search Enterprise +
     Atmosphere*; each area is asked at most once per 30 min. Turn it off
     with `--dart-define=GOOGLE_EV=false`.
   - Station photos, only when a station's details open: one *Text Search
     Pro* per station and phone to find it on Google (35,000 a month free in
     India, then $9.60 per 1,000), then one *Place Details Photos* per
     picture looked at (7,000 a month free, then $2.10 per 1,000). Turn it
     off with `--dart-define=STATION_PHOTOS=false`. To cap the bill, set a
     daily quota on "GetPhotoMediaRequest" and "SearchTextRequest" in Google
     Cloud → Places API (New) → Quotas. Past the cap the app shows its
     "Couldn't load photos" panel.
   - Routes (traffic-aware, up to 3 stops): drive and arrival times.
   - Geocoding: long-press on the map drops a pin with its address, and
     backs up Text Search.
   Set a budget alert in Google Cloud → Billing.
7. **Phone codes**: who sends and checks them depends on the build.

   | Build | Code |
   |---|---|
   | nothing set | demo: no SMS, always 123456, fills in by itself |
   | `POWERBUNK_API_BASE=https://host/api/v1` | the team's server (`/auth/phone/start` and `/verify`) |
   | `REAL_OTP=true` only | Firebase SMS (needs Phone ON in Firebase, Blaze and the SHA-256 fingerprints) |

   The team's server uses a fixed test code until the SMS service is added
   there; the app needs no change for that. `REAL_OTP=true` together with the
   server means "real codes only": the app then refuses a server that still
   uses its test code. Every Play Store or App Store build must have it. The
   Android bundle build checks this by itself, the iOS build does not.
8. **Signing in is compulsory**: the login page comes after the splash, and
   again after logging out or deleting the account. So Google's reviewers need
   the test number and its code (section 1c, step 2).

> **MySQL instead of Firestore:** see `server/README.md`. Builds without
> `API_BASE_URL` or `POWERBUNK_API_BASE` keep using Firebase, so don't set it for a store release
> until the server is live on https.

## 1c. Before the first Play Store release

1. Publish the rules before anyone gets the new build:
   `firebase deploy --only firestore:rules`. No index file is needed: our
   database is Firestore Enterprise edition, where queries run without
   indexes. Until the rules are live,
   Delete account and Block fail with an error, and so does the last step of
   phone sign-in in a `REAL_OTP` or `POWERBUNK_API_BASE` build.
2. For Google's reviewers: signing in is compulsory, so they need a number
   and a fixed code. Give both in Play Console → App content → App access,
   and never put them in this repo.
   - With `POWERBUNK_API_BASE`: set `OTP_REVIEW_PHONE` and `OTP_REVIEW_CODE`
     on the team's server. They work in production too; an easy code such as
     123456 stops the server from starting.
   - With Firebase SMS: Firebase console → Authentication → Sign-in method →
     Phone → Phone numbers for testing.
3. To make old versions update: Firestore → `app_config/app_version` →
   `minBuildAndroid` (number) = the lowest build number that may still run
   (the number after `+` in pubspec.yaml). No document = all may run. Raise it
   only when the newer version is live on Google Play. Builds made before this
   screen existed can't be stopped this way.

## 1b. After this update (filters, Green impact, icon)

1. Publish the new Firestore rules (adds `users/{uid}/sessions` for logged
   charges, and the "Van & truck" vehicle type): `firebase deploy --only firestore:rules`, or paste
   `firestore.rules` into Console → Firestore (database `powerbunk`) →
   Rules → Publish.
2. Regenerate the launcher icons from `assets/brand`:
   `dart run flutter_launcher_icons` (and `dart run flutter_native_splash:create`
   so the Android 12 splash uses the new logo size).
3. Brand logos (Add vehicle, My vehicles): get a free client ID at
   brandfetch.com/developers and add `"BRANDFETCH_CLIENT_ID"` to env.json.
   Without it the app shows initials badges. Logos must load from
   Brandfetch's CDN (their terms); don't download them into the app.
4. Petrol price for Green impact lives in `lib/models/charge_session.dart`
   (`ImpactRates.petrolPerLitre`). Update it when fuel prices change.

## 2. Each release

1. Bump `version:` in pubspec.yaml (e.g. `1.0.0+1` → `1.0.1+2`; the number
   after `+` must go up on every upload).
2. Build:
   ```
   flutter clean && flutter pub get
   flutter build appbundle --release --dart-define-from-file=env.json --dart-define=REAL_OTP=true
   ```
   Output: `build/app/outputs/bundle/release/app-release.aab`. Without
   `REAL_OTP=true` the bundle build stops: the demo code must not reach
   Google Play.
   For a test APK to share directly:
   `flutter build apk --release --dart-define-from-file=env.json`.

   Add `--obfuscate --split-debug-info=<folder outside this repo>` to both.
   It replaces class and function names in the compiled code, so the app is
   harder to reverse engineer. Keep that folder for every version you share:
   without it, crash reports can't be read
   (`flutter symbolize -i crash.txt -d <folder>/app.android-arm64.symbols`).
   Never commit it. The keys in `env.json` can still be found inside any APK,
   so what protects them is their Google Cloud restriction (package + SHA-1).
3. Play Console → Testing → **Internal testing** → Create release → upload
   the .aab → add testers (emails) → Save → Review → Roll out.
4. Personal developer accounts made after 13 Nov 2023 must run a **closed
   test with at least 12 testers for 14 days** before Production access.
   Start it as early as possible.

## 2b. iOS (on a Mac with Xcode)

One-time:
1. Google Cloud → Credentials → **Create API key** → Application
   restrictions: **iOS apps**, bundle ID `com.powerbunk.host.powerbunkhost`.
   API restrictions: Maps SDK for iOS, Places API (New), Routes API,
   Geocoding API. (Enable "Maps SDK for iOS" in the API Library first.)
2. Put that key in two places:
   - `env.json`: `"MAPS_API_KEY_IOS": "…"` (search, directions)
   - `ios/Flutter/Secrets.xcconfig` (copy `Secrets.example.xcconfig`):
     `MAPS_API_KEY_IOS = …` (the map itself)
3. `cd ios && pod install --repo-update && cd ..`
4. Open `ios/Runner.xcworkspace` in Xcode → Runner → Signing & Capabilities
   → tick "Automatically manage signing" → pick your Team.

Run on your iPhone: `flutter run --dart-define-from-file=env.json`
(free Apple ID works for your own phone; the app expires after 7 days).

Build an IPA (needs the paid Apple Developer Program):
```
flutter build ipa --release --dart-define-from-file=env.json
```
Output: `build/ios/ipa/*.ipa`. Upload with the **Transporter** app (Mac App
Store) → App Store Connect → TestFlight.

## 3. Test recipe (two phones)

Hosting needs the team's approval, done in the Firebase console:

1. Phone A (host): Profile → Become a host → phone code → list a charger →
   Add details (Phase 2) → Submit.
2. Console → Firestore → `users/{A uid}/chargers/{id}` → set
   `status` = `approved`. Phone A shows "Your charger is live" and the
   charger appears on everyone's map with a **Powerbunk** label.
3. Phone B (driver): tap the charger → Request to charge → Send.
4. Phone A gets a popup → Accept. Phone B sees "Host accepted", can call
   and get directions. Phone A: Charging done → amount → it shows in
   "This month".

## Known limits (v1)

- OTP is a demo (code 123456) in builds without POWERBUNK_API_BASE and
  REAL_OTP (section 1, step 7).
- Requests reach the host only while the host's app is open (push needs
  Cloud Functions, i.e. the Blaze plan).
- Charger photos are uploaded only in builds with POWERBUNK_API_BASE.
- Payments are off: drivers pay hosts at the charger.
- Filters: "Located at" (mall, hotel…) is read from names and addresses;
  ratings and "open now" come from Google, live "free now" only where
  Google or a Powerbunk host shares it. Chargers without that data drop out
  while those filters are on.

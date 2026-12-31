# Powerbunk

Find EV chargers, plan trips, and share your own charger. Flutter app for Android and iOS.

## Run it

1. Flutter with Dart 3.12 or newer.
2. Copy `env.example.json` to `env.json` and fill it in. Never commit `env.json`.
3. In Android Studio pick **Powerbunk** next to the Run button, or:

```
flutter pub get
flutter run --dart-define-from-file=env.json
```

## Which server it uses

| Build setting | Data comes from |
| --- | --- |
| `--dart-define=POWERBUNK_API_BASE=https://<api address>/api/v1` | The team backend (Node.js and MySQL), with photo upload |
| none | Firebase, the old way |

Sign-in is Firebase Authentication in both cases. Photos are sent with short-lived links from the server,
so the app holds no AWS keys.

## Check it

```
flutter analyze
flutter test
```

Building for Google Play: [RELEASE.md](RELEASE.md).

# Contributing to Genga

Thanks for taking the time to contribute.

## Before you start

- Search [existing issues](https://github.com/Prince-Mukunzi/Genga/issues) and [pull requests](https://github.com/Prince-Mukunzi/Genga/pulls) before opening a new one.
- For large changes (new features, refactors), open an issue first to discuss the approach.
- Small fixes (typos, obvious bugs) can go straight to a PR.

## Setup

Prerequisites: Flutter SDK matching the version in `pubspec.yaml`, plus Xcode (iOS) or Android Studio (Android).

```bash
git clone https://github.com/Prince-Mukunzi/Genga.git
cd Genga
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

Run the tests before submitting:

```bash
flutter test
```

## Firebase setup

The app uses Firebase for the family/spaces sync feature. To run that feature locally:

1. Create a Firebase project at [console.firebase.google.com](https://console.firebase.google.com).
2. Add an iOS and/or Android app to the project.
3. Download the config files (`GoogleService-Info.plist` for iOS, `google-services.json` for Android) and place them in the standard locations (`ios/Runner/` and `android/app/`).
4. Run `flutterfire configure` to regenerate `lib/firebase_options.dart` for your project.

The core transaction tracking and local-only features work without Firebase.

## Code style

- Follow the existing patterns. Read `CLAUDE.md` for the design and architecture rules.
- Reuse widgets from `lib/shared/` before creating new ones. If you add a shared widget, add it to the table in `CLAUDE.md`.
- Colors: `GengaColors.*` only. Typography: `GengaTypography.*` only. Motion: `GengaSprings.*` only.
- No `print` or `debugPrint` in committed code.
- Run `flutter analyze` before submitting. Zero warnings expected.

## Commits

Follow [Conventional Commits](https://www.conventionalcommits.org/):

```
feat(transactions): add recurring interval picker
fix(analytics): correct monthly totals for transfers
```

Types: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `chore`.

One logical change per commit. If you're writing "and" in the subject, split it.

## Pull requests

- Branch from `main`, name it `feat/short-description` or `fix/short-description`.
- Keep PRs focused. A PR that does one thing is easier to review.
- Screenshots or screen recordings for any UI change.
- Link the issue your PR closes (`Closes #123`).

## What to work on

Check the [open issues](https://github.com/Prince-Mukunzi/Genga/issues) for things tagged `good first issue` or `help wanted`.

## Questions

Open a [discussion](https://github.com/Prince-Mukunzi/Genga/discussions) or reach out through the About sheet in the app.

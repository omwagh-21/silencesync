# SilentSync

SilentSync helps you manage your phone's sound around your day. Create time-based routines, set quiet rules for places and meetings, manage priority callers, and review sound changes from one dashboard. The built-in assistant can help create routines from natural-language requests.

## Features

- Recurring schedules with selectable sound modes and active routine status
- Location and meeting rules alongside schedule-based automation
- Priority contacts and emergency call handling
- Activity history, light and dark themes, and an AI assistant
- Android background scheduling and sound-profile integration

Some automation features depend on platform support and system access. On Android, grant the requested Do Not Disturb, notification, location, calendar, and background execution permissions for the features you use. Permission availability varies by Android version and device manufacturer.

## Run locally

Requirements: Flutter SDK compatible with the Dart constraint in `pubspec.yaml`, and a configured Firebase project for sign-in and AI features.

```sh
flutter pub get
flutter run
```

Firebase platform configuration is in `lib/firebase_options.dart`. Replace or regenerate it for your Firebase project before using Firebase-backed features. For Android, open the project in Android Studio or build with Flutter:

```sh
flutter build apk
```

## Google sign-in setup

The app uses Firebase Authentication for Google sign-in. In the Firebase console, enable **Google** under **Authentication → Sign-in method**. The checked-in Android debug SHA-1 matches the bundled Firebase configuration; add the SHA-1 and SHA-256 of your release signing key before distributing a release build. For a web deployment, add its domain to Firebase Authentication's authorized domains.

## Project layout

- `lib/features/` contains the app's screens, models, and repositories.
- `lib/core/` contains shared theme and device services.
- `android/` contains native Android sound scheduling and background integration.
- `python_ai/` contains the optional Python AI service and its own setup notes.

## Notes

The app stores schedules and preferences locally. Review the platform permission prompts and your Firebase configuration before distributing a production build.

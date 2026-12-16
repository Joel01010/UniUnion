# UniUnion

A **student-first** campus companion for VIT Chennai that makes everyday life easier: borrow or lend small essentials or money, quickly share and discover empty classroom locations, and report or reclaim lost items through a simple lost-and-found feed.

Built with Flutter, Riverpod, go_router and Firebase (Auth, Firestore, Storage, App Check), plus on-device ML Kit for text recognition and image labeling.

## Setup

Requirements: the Flutter SDK (stable channel, Dart 3.10 or newer) and, for Android builds, the Android SDK with Java 17.

```sh
flutter pub get
flutter run
```

### Firebase

The app talks to a Firebase project. The platform config files are
`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` and
`lib/firebase_options.dart`. To point the app at a different Firebase project,
regenerate them with the FlutterFire CLI:

```sh
dart pub global activate flutterfire_cli
flutterfire configure
```

In the Firebase console, enable:

- **Authentication** with the Google sign-in provider.
- **Cloud Firestore** and **Cloud Storage**. Security rules live in `firebase/`
  and are deployed with `firebase deploy --only firestore:rules,storage`.
- **App Check**: register the Android app with the Play Integrity provider.
  Debug builds use the App Check debug provider; register the debug token that
  the app prints to the device log under App Check > Apps > Manage debug tokens.

## Tests

```sh
flutter analyze
flutter test
```

## Release build (Google Play)

### 1. Upload key

Release builds are signed with an upload key that is read from
`android/key.properties`. Create it from the template:

```sh
cp android/key.properties.example android/key.properties
```

and fill in `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Never
commit `android/key.properties` or the keystore (`*.jks`, `*.keystore`); they are
ignored by git. Back them up somewhere safe.

If `android/key.properties` is missing, release builds fall back to the debug key
so `flutter run --release` still works locally, and Gradle prints a warning that
the build is **not** uploadable.

### 2. Build the app bundle

Bump `version:` in `pubspec.yaml` (the number after `+` is the Android
`versionCode` and must increase with every upload), then:

```sh
flutter build appbundle --release
```

The bundle is written to `build/app/outputs/bundle/release/app-release.aab`.

### 3. Play App Signing

Upload the `.aab` in the Google Play Console with Play App Signing enabled. Google
re-signs the app with its own app-signing key; your keystore is only the upload
key.

### 4. SHA fingerprints for Google Sign-In

Google Sign-In only works for builds whose signing certificate is registered in
Firebase. Add **both** of these SHA-1 fingerprints (and the SHA-256 ones, which App
Check Play Integrity uses) under Firebase console > Project settings > Your apps >
Android app, then download the updated `google-services.json`:

- The **upload key** certificate:
  `keytool -list -v -keystore /path/to/upload-keystore.jks -alias upload`
- The **Play app-signing key** certificate: Play Console > your app > Test and
  release > App integrity > App signing.

For local debug builds, also add the debug key fingerprint
(`cd android && ./gradlew signingReport`).

# App ID

> Status: deferred to the final build. See `RELEASE_CHECKLIST.md`, section 1.

The Android application ID is **`com.uniunion`** (`android/app/build.gradle.kts`,
`namespace` and `applicationId`; `MainActivity` lives in `com.uniunion`).
Google Play never allows this ID to change after the first upload.

## Required before the next Android build

Firebase is still registered for the old ID
(`com.vitchennai.vit_chennai_student_utility`). Until the steps below are done,
the Android build fails with "No matching client found for package name
'com.uniunion'".

1. Firebase Console → Project settings → **Add app** → Android, package name
   `com.uniunion`. Add the SHA-1 and SHA-256 fingerprints of your upload key
   (and later of the Play app-signing key) so Google Sign-In and App Check work.
2. Download the new `google-services.json` into `android/app/`, replacing the old one.
3. Run `flutterfire configure` (choose Android) so `lib/firebase_options.dart`
   gets the new Android `appId`.
4. If Google Sign-In uses an OAuth client restricted to the old package, update
   or recreate it in Google Cloud Console → APIs & Services → Credentials.
5. Once nothing uses it, remove the old Android app from the Firebase project.

## Not changed

- The Dart package name in `pubspec.yaml` (`vit_chennai_student_utility`) is
  internal and never shown to users; renaming it would touch every import.
- The iOS bundle ID is still `com.vitchennai.vitChennaiStudentUtility`. Change
  it in Xcode and register it in Firebase before an App Store release.

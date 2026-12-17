# Final build and Play Store release checklist

Steps the app owner does by hand before and during the first Play Store
release. Code changes are already in the repository.

## 1. Firebase setup for the new app ID (`com.uniunion`)

The Android build fails until this is done ("No matching client found for
package name 'com.uniunion'").

- [ ] Firebase Console → Project settings → Add app → Android, package `com.uniunion`.
- [ ] Download the new `google-services.json` into `android/app/` (replace the old one).
- [ ] Run `flutterfire configure` (Android) to update `lib/firebase_options.dart`.
- [ ] If Google Sign-In uses an OAuth client limited to the old package, update it
      in Google Cloud Console → APIs & Services → Credentials.
- [ ] Remove the old Android app (`com.vitchennai.vit_chennai_student_utility`)
      from Firebase once nothing uses it.

## 2. Upload key and signing

- [ ] Create the upload key (keep it outside the repo, back it up with its passwords):
      `keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
- [ ] `cp android/key.properties.example android/key.properties` and fill in
      `storeFile` (absolute path), `storePassword`, `keyAlias=upload`, `keyPassword`.
- [ ] Turn on Play App Signing when creating the app in Play Console.
- [ ] Add these SHA-1 and SHA-256 fingerprints to the `com.uniunion` app in Firebase,
      then download `google-services.json` again:
  - upload key: `keytool -list -v -keystore ~/upload-keystore.jks -alias upload`
  - Play app-signing key: Play Console → Test and release → App integrity → App signing
  - debug key (local testing): `cd android && ./gradlew signingReport`

## 3. Firebase services

- [ ] Storage: Firebase Console → Storage → Get started (region near Chennai,
      e.g. asia-south1; new projects may need the Blaze plan).
- [ ] Deploy rules from the repo root: `firebase deploy --only firestore:rules,storage`.
- [ ] App Check: register the Android app with Play Integrity; add the debug token
      printed by debug builds. Turn on enforcement only after the released app's
      requests pass.
- [ ] Create the Play reviewer account in Authentication (email/password) with the
      address in `lib/core/config/app_config.dart` (`reviewerDemoEmail`).
- [ ] Do the step above RIGHT AWAY, before the rules are deployed or the app is
      shared: the rules exempt that address from email verification, so until
      the account exists anyone could sign up with it in the app and post
      unverified. Alternatively change `reviewerDemoEmail` to an inbox you
      control, and change `isReviewer()` in `firebase/firestore.rules` and
      `firebase/storage.rules` to match.
- [ ] Authentication → Sign-in method: enable **Email/Password** (and Google).
- [ ] Authentication → Templates → Email address verification: set the app name
      to "UniUnion" (Project settings → Public-facing name) and edit the sender
      name, subject and message so students recognise the email.
- [ ] Run the rules tests before deploying: `cd firebase/tests && npm ci && npm test`
      (see `firebase/tests/README.md`).

## 4. Placeholders in `lib/core/config/app_config.dart`

- [ ] `reviewerDemoEmail`, if you use a different address (keep Firestore and Storage rules in sync).
- [ ] `privacyPolicyUrl`, `termsOfUseUrl`, `accountDeletionUrl`: host the pages in
      `docs/` (GitHub Pages or Firebase Hosting) and use the final URLs.
- [ ] `supportEmail`: an inbox you control (also replace it in the `docs/` pages).

## 5. Build and test

- [ ] Raise the build number in `pubspec.yaml` (`version: 1.0.0+N`) for every upload.
- [ ] Check `targetSdk` (from your Flutter version) against Play's current
      target API level requirement.
- [ ] `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`.
- [ ] Test the release build on a real device: sign-in, posting with a photo,
      chat, report/block, account deletion.
- [ ] Test email verification: sign up with a new @vitstudent.ac.in address, check
      the email arrives (and not in spam), that posting/chat/report are blocked
      before clicking the link, and work after "I've verified".

## 6. Play Console

- [ ] Closed test with at least 12 testers for 14 days (required for personal
      developer accounts created after November 2023).
- [ ] Store listing: 512×512 icon, 1024×500 feature graphic, phone screenshots,
      description that states the app is not affiliated with VIT.
- [ ] Privacy policy URL, Data safety form (name, email, photo, location, photos,
      messages), content rating, target audience (18+), financial features
      declaration ("none"), ads declaration ("no ads").
- [ ] App access: give reviewers the demo account's email and password.
- [ ] Production: staged rollout (10% → 50% → 100%) while watching Play vitals.

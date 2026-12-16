# UniUnion legal pages

Static pages that Google Play requires:

- `privacy-policy.html` – privacy policy
- `terms.html` – terms of use, including the content rules
- `delete-account.html` – how to delete an account and its data

They must be **hosted at public URLs** before release, for example on GitHub Pages
(Settings > Pages > deploy from the `docs/` folder) or Firebase Hosting.

When they are hosted:

1. Put the final URLs in `lib/core/config/app_config.dart`
   (`privacyPolicyUrl`, `termsOfUseUrl`, `accountDeletionUrl`).
2. Replace the placeholder `support@example.com` in all three pages and in
   `AppConfig.supportEmail` with a support inbox you control.
3. Enter the privacy policy URL and the account deletion URL in Play Console
   (App content > Privacy policy, and App content > Data safety > Data deletion).

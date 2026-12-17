# Security rules tests

Tests for `firebase/firestore.rules` and `firebase/storage.rules`, run against
the local Firebase emulators with `@firebase/rules-unit-testing`. Nothing
touches the real Firebase project (the `demo-` project ID is offline-only).

Needs Node.js and Java (for the Firestore emulator).

```sh
cd firebase/tests
npm ci
npm test
```

`npm test` runs:

```sh
npx firebase emulators:exec --config ../../firebase.json --only firestore,storage \
  --project demo-uniunion "node test_chat.mjs && node test.mjs && node test_names.mjs && node test_storage.mjs"
```

It uses the repo-root `firebase.json` (the same one used to deploy the rules),
because the emulators refuse rules files outside the config's directory.
Each script prints `ok`/`FAIL` per case and ends with `ALL PASSED` or
`N FAILURES` (non-zero exit).

- `test.mjs`: users, block list, reports, listings, lost & found, empty
  classes, account deletion, email verification.
- `test_chat.mjs`: chat rooms and messages, blocking, email verification.
- `test_names.mjs`: poster names on posts (`ownerName`, `authorName`) and in
  chat rooms; closing and reopening posts.
- `test_storage.mjs`: lost & found photo uploads, email verification.

Run them after every rules change, before `firebase deploy --only firestore:rules,storage`.

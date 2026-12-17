# UniUnion: Play Console answers

Copy these into Play Console. Check every answer against the app you upload;
anything marked **Check** depends on a setting only you can see.

Files in this folder:

| File | Play Console field |
|---|---|
| `icon-512.png` | App icon (512 x 512) |
| `feature-graphic-1024x500.png` | Feature graphic |
| `screenshots/1_lendlink.png` … `6_chat.png` | Phone screenshots (1080 x 1920, made from the real screens with made-up sample data) |

Regenerate the screenshots with `flutter test tool/store_screenshots --update-goldens`
and the icon and feature graphic with the scripts in `tool/store_assets/`.

## Store listing

**App name** (30 max): `UniUnion: Campus Lend & Find` (28)

**Short description** (80 max):
`Borrow and lend, find empty classrooms and recover lost items on campus.` (72)

**Full description** (4000 max):

```
UniUnion is a student-run app that helps VIT Chennai students help each other.

LENDLINK: BORROW AND LEND
Need a calculator for tomorrow's exam or a lab coat for one session? Post a request, see what other students need, and agree a handover place in chat. Lending is free; UniUnion handles no money.

ROOMRADAR: FIND AN EMPTY CLASSROOM
Spotted an empty room for group study? Share it with the block and room number. Posts expire on their own, so the list stays fresh.

REFIND: LOST AND FOUND
Report something you lost or found, add a photo and where it was. AI Scan suggests a title and tags from the photo, right on your phone.

CHAT
Message the student behind a post to sort out the details. Report or block anyone who misbehaves.

BUILT FOR STUDENTS
Sign in with your college email. You need to verify your email before you can post, chat or report, so everyone you meet in the app is a fellow student.

UniUnion is an independent student project. It is not affiliated with, endorsed by or operated by VIT (Vellore Institute of Technology).
```

**App category:** Education (Social would also fit).
**Tags:** pick from Play's list, e.g. Education, Productivity.
**Contact email:** the support inbox that replaces `support@example.com`.
**Privacy policy URL:** where you host `docs/privacy-policy.html`.

## App content

**Privacy policy:** hosted `docs/privacy-policy.html` URL.

**Ads:** No, the app has no ads.

**App access:** Some functionality is restricted. Add instructions:
- Name: Reviewer account
- Username: the address in `AppConfig.reviewerDemoEmail` (default `play-reviewer@uniunion.app`)
- Password: the one you set when you create it in Firebase Authentication
- Note: "Sign in with Email on the login screen. The app is limited to VIT Chennai
  student emails; this reviewer account is exempt from that and from email
  verification."

**Content rating** (IARC questionnaire), category *Social or communication*:
- Users can interact or exchange information: **Yes** (chat, public posts).
- Shares the user's current physical location with other users: **Yes**. On a
  lost & found post the app can fill in the address from the phone's GPS (the
  user can edit it), and other students see that address.
- Users can buy digital goods: No. Gambling: No. Violence, sexual content,
  profanity, drugs: No (user-generated content is moderated by reports and blocks).

**Target audience and content:** 18 and over only. Not designed for children.

**News app:** No. **COVID-19 contact tracing:** No. **Government app:** No.
**Financial features:** "My app doesn't provide any financial features".
**Health apps:** No health features.

**Data safety.** Answers that match the privacy policy:

| Question | Answer |
|---|---|
| Does the app collect or share user data? | Yes |
| Is all collected data encrypted in transit? | Yes |
| Can users request deletion? | Yes, in the app (Profile → Delete account) and at the hosted `delete-account.html` URL |

Data types collected (none are shared with third parties; Firebase and ML Kit
act as service providers, which Play does not count as sharing):

| Data type | Collected | Optional? | Purposes |
|---|---|---|---|
| Personal info → Name | Yes | Required | App functionality, Account management |
| Personal info → Email address | Yes | Required | App functionality, Account management |
| Personal info → User IDs | Yes | Required | App functionality, Account management |
| Location → Approximate location | Yes | Optional | App functionality |
| Location → Precise location | Yes (GPS, turned into an address on lost & found posts) | Optional | App functionality |
| Photos and videos → Photos | Yes | Optional | App functionality |
| Messages → Other in-app messages | Yes | Required for chat | App functionality |
| App activity → Other user-generated content (posts, reports) | Yes | Required | App functionality, Fraud prevention, security and compliance |
| App info and performance → Diagnostics | Yes (ML Kit sends anonymous diagnostics such as device model, app version and latency) | Required | Analytics |
| Device or other IDs | Yes (Firebase App Check and Auth use device/installation identifiers) | Required | Fraud prevention, security and compliance |

**Check** the last two rows against Google's own disclosure pages before you submit:
ML Kit (https://developers.google.com/ml-kit/android-data-disclosure) and Firebase
(https://firebase.google.com/docs/android/play-data-disclosure).

Data is processed ephemerally? No (it is stored in Firebase).

## Release notes for the first release

```
<en-IN>
First release of UniUnion: borrow and lend items, find empty classrooms, and report lost and found items with photos and in-app chat.
</en-IN>
```

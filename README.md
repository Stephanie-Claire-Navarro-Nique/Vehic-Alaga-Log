# Vehic-Alaga Log

*Sakay ko. Alaga ko.*

A Flutter mobile app that helps an owner look after their motorcycle, car or bicycle: service history, fuel and
km/L, pre-trip checks, maintenance reminders, document expiry dates, stats, and backups. The data is saved in
Cloud Firestore, and every account only sees its own data.

## Features

| Area | What it does |
| --- | --- |
| Account | Register with a username, password and a recovery question, log in, reset a forgotten password with the recovery question, change password, log out |
| Vehicles | Several vehicles per account (motorcycle, car, bicycle, other), switch the active vehicle, archive, delete with a typed confirmation, update or reset the odometer |
| Services | Add, view, edit and delete services with cost, shop or DIY, notes and a photo. Search and filter the history |
| Fuel | Add, edit and delete fill-ups. Works out km/L between full tanks, with average and monthly cost |
| Checks | Pre-trip checklists (BLOWBAGETS, POWDER, BLOW, and ABC for bicycles). Problems stay open until marked fixed |
| Reminders | Service rules by distance and months, with ready-made starter rules. Shows what is due, due soon or fine, and logs a service in one tap |
| Documents | Registration, insurance and license dates with expiry status and a photo of the paper |
| Stats | Monthly cost, cost by category and the km/L trend |
| Settings | Theme (light, dark or system), reminder notifications and times, due-soon limits |
| Backup | Back up all data to a JSON file, export service or fuel history as CSV, and restore from a file |

## Built with

- Flutter and Dart (Material 3 through the `material_ui` package)
- Firebase Authentication and Cloud Firestore
- Cloudinary for photos (unsigned upload)
- `provider` for state management
- `flutter_local_notifications` for reminders that work offline
- `share_plus` and `file_picker` for backup files

## How the code is organized

```
lib/
  controllers/   state for each feature (ChangeNotifier)
  logic/         plain Dart rules (km/L, due dates, backup format, CSV), no Flutter code
  models/        data classes that match the Firestore documents
  screens/       the screens
  services/      the only files that talk to Firebase, Cloudinary and the phone
  theme/         colors and styles
  utils/         validators, formatters, error handling
  widgets/       small reusable widgets
test/            unit tests for the logic and the validators
```

The screens never call Firebase directly: screens call a controller, the controller calls a service, and the
service reads or writes Cloud Firestore. Every write goes through one error-handling helper, so problems such as
no internet or permission denied show a clear message instead of a crash.

## Data and security

Each document has a `userId`. The rules in `firestore.rules` let an owner read, create, update and delete only
documents that carry their own id. Collections: `recovery_vaults` (see below), `vehicles`, `service_records`, `reminder_rules`, `fuel_logs`,
`check_sessions`, `documents`.

Login uses a username. Firebase Authentication needs an email, so the app turns the username into a private
address (`username@vehic-alaga.app`). There is no real email, so a reset link cannot be sent. Instead the owner
picks a **recovery question** (for example "When is your birthday?") and an answer when registering.

### Forgot password

1. On the login screen the owner taps **Forgot password?**, types the username and sees the recovery question.
2. The owner types the answer and a new password. A correct answer changes the password and goes back to login.

How it works: Firebase Authentication cannot change the password of someone who is logged out, and there is no
email. So at registration (and every time the password is changed) the app saves a locked copy of the password in
`recovery_vaults/{username}`. The lock key is made from the answer with PBKDF2-HMAC-SHA256 (50,000 rounds, random
salt), and the copy is protected with an HMAC, so a wrong answer cannot open it. The answer itself is never stored.
A correct answer opens the copy, the app logs in once with the old password, sets the new one, and saves a fresh
locked copy. The code is in `lib/logic/recovery_crypto.dart` and `lib/services/auth_service.dart`.

Limits to know: the strength of the reset is the strength of the answer (a birthday is easy to guess, a pet's
name less so), and **Change password** asks for the question and answer again so the saved copy stays current.
Accounts made before this feature have no recovery question until their next password change. Google-only
accounts have no password, so they do not use this.

Add this to `firestore.rules` and publish it (Firestore Database, Rules), inside `match /databases/{database}/documents`:

```
match /recovery_vaults/{username} {
  // The Forgot password screen reads one vault while logged out.
  // Listing all vaults is not allowed.
  allow get: if true;
  allow list: if false;
  // Only the owner of that username can create, change or delete it.
  allow create, update, delete: if request.auth != null
      && request.auth.token.email == username + '@vehic-alaga.app';
}
```

The strongest version of this feature would use a Cloud Function with the Firebase Admin SDK, so the password
copy is not needed at all. That needs the Blaze (pay as you go) plan, so this project does not use it.

## Run it

1. Install Flutter and an Android emulator or a phone.
2. Create a Firebase project, add a Firestore database, and turn on Email/Password sign-in.
3. Run `flutterfire configure` to create `lib/firebase_options.dart`.
4. Publish `firestore.rules` in the Firebase console (Firestore Database, Rules).
5. Create a free Cloudinary account and an **unsigned** upload preset. Put your cloud name and preset name in
   `lib/utils/app_constants.dart`. Never put the Cloudinary API secret in the app.
6. Run:

```
flutter pub get
flutter analyze
flutter test
flutter run
```

## Tests

`flutter test` checks the rules that do not need a phone or internet: km/L, due dates and reminder schedules,
the odometer rules, input validation, document status, the backup file format and restore, the CSV export, the
checklists, and the recovery vault (PBKDF2 test vectors, right and wrong answers, damaged data).

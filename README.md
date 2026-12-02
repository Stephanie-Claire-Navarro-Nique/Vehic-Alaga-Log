# Vehic-Alaga Log

*Sakay ko. Alaga ko.*

A Flutter mobile app that helps an owner look after their motorcycle, car or bicycle: service history, fuel and
km/L, pre-trip checks, maintenance reminders, document expiry dates, stats, and backups. The data is saved in
Cloud Firestore, and every account only sees its own data.

## Features

| Area | What it does |
| --- | --- |
| Account | Register and log in with a username and password (Firebase Authentication), change password, log out |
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
documents that carry their own id. Collections: `vehicles`, `service_records`, `reminder_rules`, `fuel_logs`,
`check_sessions`, `documents`.

Login uses a username. Firebase Authentication needs an email, so the app turns the username into a private
address (`username@vehic-alaga.app`). There is no real email, so there is no "forgot password": an owner who
forgets the password has to register again.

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
the odometer rules, input validation, document status, the backup file format and restore, the CSV export, and
the checklists.

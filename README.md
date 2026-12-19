<div align="center">

<img src="assets/images/logo_title.png" width="320" alt="Vehic-Alaga Log">

# Vehic-Alaga Log

**Sakay ko, alaga ko.** A mobile vehicle maintenance and fuel log for motorcycles, cars and bicycles.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?logo=firebase&logoColor=black)
![Cloudinary](https://img.shields.io/badge/Cloudinary-3448C5?logo=cloudinary&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

</div>

---

## About

Vehic-Alaga Log helps vehicle owners keep track of what was done to their vehicle, what is due next, and how much it costs. Owners create an account, add a profile for each vehicle, log services and fuel-ups using the odometer, and see a green, yellow or red status for every maintenance item, all from their phone. Data is stored in Cloud Firestore, so it stays tied to each owner's account, and changes made offline are queued and sent when the signal returns.

The name blends *vehic* (vehicle), *alaga* (Filipino for "care") and *log* (record).

## Features

- **Accounts**: register with a username, password and recovery question; log in; reset a forgotten password; change the password or only the recovery question; change the profile picture; log out; delete the account. Google Sign-In is also available.
- **Vehicle and odometer management**: several vehicles per account (motorcycle, car, bicycle, other; make, model, year and plate are required for a motorcycle or car), a vehicle switcher, archive and permanent delete with a typed confirmation, and odometer checks (rejects lower readings, confirms big jumps, supports a reset).
- **Service logging and history**: record name, date, odometer, cost, shop or DIY, note and a receipt photo. Photos picked offline upload later when the app is open and online. Search and filter the history, then view, edit or delete a record.
- **Reminders and next-due status**: rules by distance, months or both, starting from ready-made templates for each vehicle type. Shows OK, Due soon, Overdue or No record yet, with local notifications.
- **Fuel log and efficiency**: log fill-ups and see km/L between full tanks, the average, and monthly fuel cost.
- **Pre-trip checks**: BLOWBAGETS, POWDER, BLOW (ABC for bicycles, an own list for other vehicles); checklists can be added or removed. Problems stay open until marked fixed.
- **Documents**: registration, insurance, emission and driver license dates with days-left chips and expiry warnings. The driver license is saved once for all vehicles.
- **Dashboard and stats**: one-screen summary, monthly cost, cost by category, cost per km and km/L trend.
- **Settings and data safety**: light, dark or system theme, due-soon limits, reminder time, editable dropdown lists (make, model, service names, document titles), and backup to JSON, export to CSV or PDF (choose a report and a date range; the PDF is a portrait report with a summary, charts, and who exported it and when), and restore from a file (records that are already saved are skipped, so only new ones are added).

## Screenshots

| Log in | Create account | Home (no vehicle yet) |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01-login.png" width="210"> | <img src="docs/screenshots/02-register.png" width="210"> | <img src="docs/screenshots/03-home-empty.png" width="210"> |

| Add vehicle | Services (empty) | Fuel (empty) |
|:---:|:---:|:---:|
| <img src="docs/screenshots/04-add-vehicle.png" width="210"> | <img src="docs/screenshots/05-services-empty.png" width="210"> | <img src="docs/screenshots/06-fuel-empty.png" width="210"> |

| Checks (empty) | Documents (empty) | Dashboard |
|:---:|:---:|:---:|
| <img src="docs/screenshots/07-checks-empty.png" width="210"> | <img src="docs/screenshots/08-documents-empty.png" width="210"> | <img src="docs/screenshots/09-dashboard.png" width="210"> |

| Choose vehicle | Vehicle list | More menu |
|:---:|:---:|:---:|
| <img src="docs/screenshots/10-choose-vehicle.png" width="210"> | <img src="docs/screenshots/11-vehicle-list.png" width="210"> | <img src="docs/screenshots/12-more-menu.png" width="210"> |

| Update odometer | Odometer too low | Big jump check |
|:---:|:---:|:---:|
| <img src="docs/screenshots/13-update-odometer.png" width="210"> | <img src="docs/screenshots/14-odometer-too-low.png" width="210"> | <img src="docs/screenshots/15-odometer-big-jump.png" width="210"> |

| Reset odometer | Add service | Service history |
|:---:|:---:|:---:|
| <img src="docs/screenshots/16-odometer-reset.png" width="210"> | <img src="docs/screenshots/17-add-service.png" width="210"> | <img src="docs/screenshots/18-service-history.png" width="210"> |

| Filter services | Service details | Reminders |
|:---:|:---:|:---:|
| <img src="docs/screenshots/19-filter-services.png" width="210"> | <img src="docs/screenshots/20-service-details.png" width="210"> | <img src="docs/screenshots/21-reminders.png" width="210"> |

| Edit reminder rule | Fuel log | Add fuel |
|:---:|:---:|:---:|
| <img src="docs/screenshots/22-edit-rule.png" width="210"> | <img src="docs/screenshots/23-fuel-log.png" width="210"> | <img src="docs/screenshots/24-add-fuel.png" width="210"> |

| Pre-trip checklists | Run a check | Open problems and history |
|:---:|:---:|:---:|
| <img src="docs/screenshots/25-checklists.png" width="210"> | <img src="docs/screenshots/26-run-check.png" width="210"> | <img src="docs/screenshots/27-check-history.png" width="210"> |

| Documents | Add document | Stats |
|:---:|:---:|:---:|
| <img src="docs/screenshots/28-documents.png" width="210"> | <img src="docs/screenshots/29-add-document.png" width="210"> | <img src="docs/screenshots/30-stats.png" width="210"> |

| Settings | Allow reminders | Test notification |
|:---:|:---:|:---:|
| <img src="docs/screenshots/31-settings.png" width="210"> | <img src="docs/screenshots/32-allow-reminders.png" width="210"> | <img src="docs/screenshots/33-test-notification.png" width="210"> |

| Backup and export | Change password |
|:---:|:---:|
| <img src="docs/screenshots/34-backup-export.png" width="210"> | <img src="docs/screenshots/35-change-password.png" width="210"> |

## Download

An Android APK is available for testing:

**[Download Vehic-Alaga Log APK](https://github.com/Stephanie-Claire-Navarro-Nique/Vehic-Alaga-Log/releases/download/v1.1.0/Vehic-Alaga-Log.apk)**

How to install:

1. Open the link on an Android phone and download the file.
2. Allow **Install unknown apps** for your browser or Drive when Android asks.
3. If Google Play Protect shows a warning, tap **Install anyway**. This appears because the app is not from the Play Store.
4. Open the app, tap **Create an account**, choose a recovery question, and register. Or use **Continue with Google**.

## Tech Stack

| Part | Technology |
|---|---|
| App | Flutter (Dart), Material 3 |
| Authentication | Firebase Authentication (username/password and Google), google_sign_in, crypto (recovery answer) |
| Database | Cloud Firestore (offline queue) |
| Image storage | Cloudinary (unsigned upload preset) |
| State management | provider (ChangeNotifier controllers) |
| Local settings | shared_preferences |
| Reminders | flutter_local_notifications, timezone |
| Photos | image_picker, cloudinary_public, image |
| Backup and export | share_plus, file_picker, pdf, path_provider |
| Formatting | intl |

## Project Structure

```
lib/
├── controllers/   State for each feature (ChangeNotifier)
├── logic/         Plain Dart rules: km/L, due dates, backup format, CSV/PDF export
├── models/        Data classes that match the Firestore documents
├── screens/       App pages (login, dashboard, services, fuel, checks, settings...)
├── services/      Auth, Firestore, Cloudinary, notification and backup logic
├── theme/         Colors and styles
├── utils/         Validators, formatters, error handling
├── widgets/       Reusable UI parts
└── main.dart      App entry point
test/              Unit tests for the logic and validators
```

Screens call a controller, the controller calls a service, and only the service classes talk to Firebase, Cloudinary and the phone.

## Getting Started (for developers)

### Requirements

- Flutter SDK
- An Android phone or emulator
- A Firebase project and a Cloudinary account (both have free plans)

### 1. Clone and install

```bash
git clone https://github.com/Stephanie-Claire-Navarro-Nique/Vehic-Alaga-Log.git
cd Vehic-Alaga-Log
flutter pub get
```

### 2. Set up Firebase

1. Create a Firebase project and add an Android app.
2. In **Authentication**, enable **Email/Password** and **Google**.
3. Create a **Cloud Firestore** database.
4. Add your **SHA-1** and **SHA-256** fingerprints in Project settings (run `gradlew signingReport` inside the `android` folder).
5. Download `google-services.json` into `android/app/` and generate `lib/firebase_options.dart` with FlutterFire (`flutterfire configure`).
6. Publish `firestore.rules` in **Firestore Database → Rules**.

### 3. Set up Cloudinary

1. In Cloudinary, go to **Settings → Upload → Add upload preset** and set **Signing mode** to **Unsigned**.
2. Put your cloud name and preset name in `lib/utils/app_constants.dart`. Never put the Cloudinary API secret in the app.

### 4. Run or build

```bash
flutter analyze
flutter test
flutter run
flutter build apk --release
```

The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.

## Data and Security

Every document has a `userId`, and the Firestore rules let an owner read and write only their own records. Collections: `recovery_vaults`, `vehicles`, `service_records`, `reminder_rules`, `fuel_logs`, `check_sessions`, `documents`, `choices` (the editable dropdown lists).

Login uses a username. Firebase Authentication needs an email, so the app turns the username into a private address (`username@vehic-alaga.app`). Because there is no real email, a reset link cannot be sent. Instead, the owner picks a **recovery question** and answer at registration.

<details>
<summary><b>How Forgot password works</b></summary>

1. On the login screen the owner taps **Forgot password?**, types the username and sees the recovery question.
2. The owner types the answer and a new password. A correct answer changes the password and returns to login.

At registration (and every password change) the app saves a locked copy of the password in `recovery_vaults/{username}`. The lock key comes from the answer using PBKDF2-HMAC-SHA256 (50,000 rounds, random salt), and the copy is protected with an HMAC, so a wrong answer cannot open it. The answer itself is never stored. Code: `lib/logic/recovery_crypto.dart` and `lib/services/auth_service.dart`.

Add this to `firestore.rules`, inside `match /databases/{database}/documents`:

```
match /recovery_vaults/{username} {
  allow get: if true;
  allow list: if false;
  allow create, update, delete: if request.auth != null
      && request.auth.token.email == username + '@vehic-alaga.app';
}
```

</details>

## Troubleshooting

| Problem | Likely cause |
|---|---|
| Google sign-in shows "developer error" or code 10 | The SHA fingerprints are missing or wrong in Firebase |
| Photo upload fails | The Cloudinary cloud name or preset name is misspelled, or the preset isn't **Unsigned** |
| Can't reset a password | The account was made before recovery questions existed, or it is a Google-only account |
| Reminders don't arrive | Notifications are off in Settings, or the phone brand stops background apps; use **Send test notification** |
| Build says it needs symlink support (Windows) | Turn on **Developer Mode** in Windows settings |

## Known Limitations

- Android only (no iOS build).
- The Cloudinary upload preset is unsigned, so anyone who knows its name could upload images. This is acceptable for a school project; a signed upload should be used in production.
- The strength of the password reset equals the strength of the recovery answer.
- Photos are not inside the backup file; the file keeps their links.
- Google Sign-In depends on the SHA fingerprints of the computer that built the app.

## Author

**Stephanie Claire Nique**, CCE106/L (3472) Applications Dev't and Emerging Technologies
University of Mindanao, Davao City
Submitted to Prof. Jhuvizier Yamaguchi, December 2026

Made for academic purposes.

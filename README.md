# Cancelr

A Flutter mobile application developed for **CS310 – Mobile Application Development**.

## About

Many people sign up for free trials and subscriptions (streaming services, software, apps) and forget to cancel them in time, resulting in unwanted charges. **Cancelr** lets users keep track of all their free trials and subscriptions in one place and sends reminders before a trial ends or a payment is due, so they can decide whether to cancel or continue before they are charged.

**Intended users:** Anyone who uses free trials or multiple subscriptions, especially students and young adults managing a limited budget.

## Planned Features

- Add, edit and delete free trials / subscriptions (name, end date, price)
- List of upcoming trial expirations and payment dates
- Reminder notifications before a trial ends
- User sign up / log in

## Running the app

**Flutter version:** 3.50.0 (stable channel)

1. Install Flutter and Android Studio, then make sure `flutter doctor` shows no errors for Flutter and the Android toolchain.
2. Start an Android emulator (Android Studio → Device Manager) or an iOS simulator.
3. In the project folder, run:

```
flutter pub get
flutter run
```

Run the tests with `flutter test`.

### Firebase

The app uses Firebase Authentication and Cloud Firestore (project `cancelr-def34`). The config files `lib/firebase_options.dart` and `android/app/google-services.json` are already in the repo, so no extra setup is needed to run the app.

- Each user's entries are stored in `users/{uid}/subscriptions`.
- Firestore security rules only let a signed-in user read and write their own `users/{uid}` data.
- If you change Firebase settings, regenerate the config with `flutterfire configure`.

## Project structure

```
lib/
  main.dart, app.dart   app entry point, theme and routes
  theme/                colors, text styles and spacing shared by all screens
  models/               Subscription model with fromMap / toMap for Firestore
  services/             Firestore and Firebase Auth access, drafts and reminders
  providers/            ChangeNotifier providers that hold app state
  data/                 sample entries for testing
  routes/               route names for every screen
  widgets/              reusable widgets (buttons, text fields, filter row, logo, bottom bar, dialogs)
  screens/              one file per screen
assets/
  fonts/                Anton and Space Grotesk (Open Font License)
  images/               local images (app logo)
```

## Group Details

**Group:** 33

| Name | Student ID | GitHub |
|------|------------|--------|
| Barkın Akel | 34223 | @barkinakel |
| Onat Köse | 34383 | @koseonat |
| Zeynep Sezer | 34132 | @zeynepsezer827 |
| Boran Öztaş | 34168 | @boranoztas |

## Tech Stack

- Flutter (Dart)
- Firebase Authentication and Cloud Firestore
- Provider for state management
- Shared Preferences for local settings
- Flutter Local Notifications for reminders

# Smart Walking Aid

Smart Walking Aid is a Flutter mobile app for fall detection, gait analysis,
caregiver monitoring, and emergency alerts. It combines phone IMU sensor data
with a rule-based classifier to distinguish likely patient falls from common
false positives such as a dropped or slammed phone.

## Highlights

- Real-time accelerometer and gyroscope monitoring with a 50 Hz IMU pipeline.
- Fall state machine: normal -> free fall/direct impact -> impact -> stillness
  -> confirmed alert.
- Patient-fall vs phone-drop classification using impact strength, low-G
  streaks, post-impact stillness, rotation pattern, and walking context.
- Gait analysis with step counting, cadence, and gait stability metrics.
- Patient and caregiver flows backed by Firebase Auth and Cloud Firestore.
- Emergency alerts through local notifications, vibration, phone call intent,
  Twilio SMS, and manual SMS fallback.
- Firebase Cloud Function for notifying linked caregivers when a fall event is
  created.
- Automated tests for fall detection, phone-drop rejection, normal motion, and
  gait analysis behavior.

## Tech Stack

- Flutter and Dart
- Firebase Auth, Cloud Firestore, Firebase Messaging
- Firebase Cloud Functions on Node.js
- BLoC state management
- `sensors_plus` for IMU access
- Twilio SMS integration
- `flutter_local_notifications`, `vibration`, and `url_launcher`
- `fl_chart` for gait reporting visuals

## Project Structure

```text
lib/
  core/
    constants/        App thresholds, storage keys, and sensor data models
    services/         Auth, alerts, caregivers, sensors, and Twilio integration
    utils/            Fall detector and gait analyzer
  features/
    auth/             Login, signup, and auth gate
    caregiver/        Caregiver dashboard and patient status views
    fall_detection/   BLoC events, state, and detection orchestration
    gait_analysis/    Gait report screen
    home/             Patient home and monitoring UI
    patient/          Patient profile and pairing
    settings/         Alert and emergency contact settings
  shared/
    models/           Firestore-backed domain models
    theme/            App theme and reusable styling

functions/
  index.js            Firestore trigger for caregiver notifications
```

## Getting Started

Install Flutter dependencies:

```sh
flutter pub get
```

Install Firebase Functions dependencies:

```sh
cd functions
npm install
```

Run the app:

```sh
flutter run \
  --dart-define=FIREBASE_ANDROID_API_KEY=your_android_api_key \
  --dart-define=FIREBASE_ANDROID_APP_ID=your_android_app_id \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=your_sender_id \
  --dart-define=FIREBASE_PROJECT_ID=your_project_id \
  --dart-define=FIREBASE_STORAGE_BUCKET=your_storage_bucket
```

## Firebase Configuration

Firebase client keys are intentionally not committed. For local Android builds,
copy `android/app/google-services.json.example` to
`android/app/google-services.json` and fill it with values from your Firebase
project. The real `google-services.json` file is ignored by Git.

The Flutter app also reads Firebase options from `--dart-define` values:

```sh
--dart-define=FIREBASE_ANDROID_API_KEY=your_android_api_key
--dart-define=FIREBASE_ANDROID_APP_ID=your_android_app_id
--dart-define=FIREBASE_MESSAGING_SENDER_ID=your_sender_id
--dart-define=FIREBASE_PROJECT_ID=your_project_id
--dart-define=FIREBASE_STORAGE_BUCKET=your_storage_bucket
```

## SMS Configuration

Twilio credentials are read from compile-time environment values so secrets are
not committed to source control:

```sh
flutter run \
  --dart-define=TWILIO_ACCOUNT_SID=your_account_sid \
  --dart-define=TWILIO_AUTH_TOKEN=your_auth_token \
  --dart-define=TWILIO_PHONE_NUMBER=your_twilio_phone
```

Use the same `--dart-define` values for release builds. If these values are not
provided, the app falls back to opening the device SMS app for manual sending
where supported.

For Firebase Functions, copy `functions/.env.example` to `functions/.env` and
fill in the Twilio values locally. The real `.env` file is ignored by Git.

## Quality Checks

Run these before handing off changes:

```sh
flutter analyze
flutter test
flutter build apk --debug
```

Current validation status:

- `flutter analyze`: passing
- `flutter test`: passing

## Portfolio Notes

This project is strongest when presented as a mobile health and safety app with
real sensor processing, false-positive handling, and caregiver alerting. Good
demo points are the fall simulation flow, the caregiver dashboard, the gait
report screen, and the tests that prove phone-drop patterns do not trigger real
fall alerts.

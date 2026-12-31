# LabourLink

A Flutter marketplace for local services. Customers post jobs with a budget and bidding deadline. Workers offer prices, and customers compare bids, choose a worker and review completed work.

## Features

- Customer accounts, email verification and role switching
- Worker profiles, service areas, skills and availability
- Reverse bidding with editable offers, withdrawal and deadlines
- Nearby worker search using GPS and OpenStreetMap
- Ratings and service-specific reviews
- In-app alerts and optional Firebase Cloud Messaging
- Personalized worker recommendations using previous activity

Private bid chat, complaint handling and a local admin panel support both roles.

## Run a development copy

Use Flutter with Dart 3, the Android SDK or Chrome, and a separate Firebase project. Enable Email/Password authentication and Cloud Firestore. Install the Firebase CLI and FlutterFire CLI and sign in.

1. Run `flutter pub get`.
2. Run `flutterfire configure --project=YOUR_PROJECT_ID` for Android and web. Generate `lib/firebase_options.dart` and verify that `android/app/google-services.json` matches your Android app.
3. Review `firebase.json` and deploy the included rules to your own project using `firebase deploy --only firestore:rules --project YOUR_PROJECT_ID`.
4. For browser notifications, copy `web/firebase-messaging-sw.example.js` to `web/firebase-messaging-sw.js`, enter your Firebase web settings and supply your public Web Push key with `--dart-define=FCM_WEB_VAPID_KEY=YOUR_PUBLIC_KEY`.
5. Run `flutter run` on Android or `flutter run -d chrome` for web. Run `flutter test` for the Flutter tests.

## Architecture and documentation

Flutter clients use Firebase Authentication and Firestore. A separate Node.js sender handles push delivery. Before using the optional Node.js services, replace the original project ID in admin_panel/firebase.js, admin_panel/public/app.js and functions/local-sender.js with your own. Keep service account credentials outside this repository.

- [Admin setup](admin_panel/README.md)
- [Notifications](NOTIFICATIONS.md)
- [Recommendations](RECOMMENDATIONS.md)
- [Chat](CHAT.md)
- [State diagram](LabourLink_State_Machine.svg)

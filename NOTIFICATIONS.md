# LabourLink push notifications on Spark

Run one sender on a trusted PC with Node.js and internet access. The sender uses Firestore and Firebase Cloud Messaging directly. No paid functions deployment is needed. Firestore's free quotas still apply. The app does not need to be open on the recipient's device.

## Start or restart the sender

1. If dependencies are missing, run `npm.cmd ci --prefix functions` from the project root.
2. Drag your Firebase Admin JSON file onto `Start-Notifications.cmd` in Windows Explorer. Alternatively set GOOGLE_APPLICATION_CREDENTIALS to its absolute path and run `node functions/local-sender.js`. The launcher also accepts a private file at `%APPDATA%\LabourLink\firebase-admin.json`.
3. Look for both “Listening for jobs” and “Listening for notifications”. Leave the window open. Ctrl+C stops the sender. Start it again after shutdown or if the IDE background process ends.
4. With credentials configured, `node functions/local-sender.js --check` checks both Firestore and FCM without sending an alert. Run `node --test functions/alerts.test.js functions/sender.test.js` for offline tests.

Keep the service account file private and outside the project. Do not put it in Flutter assets, Git, or a web directory. Never run the local sender alongside deployed notification functions or another sender on a different PC.

The first start ignores historical records. Later restarts can catch up on records created in the last hour. The local delivery journal stores hashes and timestamps under the user's LabourLink application data folder. Delivery is best effort. A crash between FCM accepting a message and writing the journal can repeat a notification.

## Test with two accounts

1. Open the new Android app or serve the web build at an HTTPS origin or localhost. Keep the same browser origin and port for repeat tests. The browser public key can be overridden at build time with --dart-define=FCM_WEB_VAPID_KEY=PUBLIC_KEY.
2. Use separate devices or browser profiles for a customer and a worker. In each account, select a role, open Alerts, enable push alerts and grant permission. Verify a device document appears under the correct user. Do not share its token.
3. Set the worker to Available, complete the worker profile, choose a skill and save a public service pin. Close the app normally while signed in. Do not force-stop it in Android settings.
4. Post a new open job with that skill and a public area pin within 10 km. Expect one nearby job notification. Tap it, select Worker if prompted and check that it opens the correct job. Jobs without pins remain available in the regular job feed.
5. Close the customer app normally. Submit a bid from the worker account. Tap the customer's notification and confirm it opens the offers for that job. Test a decision and review in the opposite direction.
6. Disable push alerts and verify the in-app inbox still updates. Check notification channel, sound, vibration and Do Not Disturb settings if necessary.

If delivery fails, inspect the local sender window, browser service worker status, app permissions and Firestore device access. Notifications use a one-hour delivery window. The worker lookup reads profiles matching the trade, so monitor read volume as the marketplace grows.

## Bidding deadlines

Restart the local sender after installing this update. Keep one instance running on an internet-connected PC with sleep disabled while alerts are needed. Firestore rules enforce deadlines using the server creation time even when the sender is offline. The app displays remaining time using the phone clock, so enable automatic time.

The sender watches open jobs and checks its in-memory schedule every five seconds. It sends one reminder per current deadline in the final 15 minutes, records expiry, closes pending bids and processes deadline changes. If restarted late it reconciles overdue jobs without sending reminders for closed jobs. A missed reminder cannot be delivered on time while the sender is down. Only the latest still-active edit is announced if several edits accumulated offline.

New clients must send biddingMinutes when posting. Existing untimed jobs retain their original behavior. Editing changes the total minutes since posting. Reposting creates a fresh job with no bids and clears the old preferred appointment time.

# LabourLink Admin

The panel runs on a trusted Windows PC at http://localhost:3000. It binds only to IPv4 loopback. It uses the existing Firebase project. Keep the Firebase service account file private, outside the repository, in a folder accessible only to the machine owner. Never share it, a password or a running administrator session. Anyone with access to the service key has administrative privileges regardless of the dashboard login.

## Starting and stopping

1. Double-click Start-Admin.cmd at the project root. Node.js 22 or newer and internet access are needed. The launcher installs missing dependencies from the lockfile. Keep the console open.
2. Use the verified, authorized LabourLink email and its existing password. The dashboard checks Firebase Authentication and the UID configured locally. No default admin password exists. Only one active session is supported. The session ends after one hour or a server restart.
3. Select Sign out, then press Ctrl+C in the server window when finished. The notification sender is a separate process.
4. If you change the administrator or move the credential file, stop the server and run Setup-Admin.cmd. Enter the absolute path and verified email. Restart the panel. Access configuration stores the UID and key path under %LOCALAPPDATA%\LabourLink\Admin. No cloud admin role or mobile admin menu is created.

## Using the dashboard

- Overview displays distinct accounts plus customer and worker counts. Dual-role accounts count in both groups. Charts show daily posting volume and top trades. Activity shows the latest job, bid and review creation times.
- Accounts includes users who have not selected a role. Customers and Workers filter the same directory. Search a name, email or ID. Select View for details, then Suspend account or Reactivate account and confirm. Suspension disables Firebase sign-in and revokes refresh tokens. Previously issued ID tokens can work until expiration. The profile remains listed and job history stays intact. The current administrator cannot suspend themselves.
- Jobs and Bids are read-only. Search by job ID and filter by status. Open View to compare amounts, dates and related records. The panel cannot read chat messages through its API.
- Reviews supports Hide and Restore. Hiding moves the original into adminReviewArchive and retains a marker so the job cannot be rated twice. Hidden ratings are excluded from worker totals. Restoring republishes the original review.
- Analytics shows job completion, cancellations, bids per request and a breakdown by trade. Settings shows the authorized account, project and refresh behavior.
- The panel polls the local server every five seconds. Firestore listeners update the server while it runs. Firebase Auth accounts refresh every minute and on manual refresh. Firestore reads and writes consume the project's existing quotas. Stop the server when unused.

## Checks

From admin_panel run npm test for isolated checks with simulated accounts and records. Run node check.js for a read-only live connection check. Use a separate test project and accounts before testing actual changes. Do not publish this local panel to the internet or expose its port through a tunnel.

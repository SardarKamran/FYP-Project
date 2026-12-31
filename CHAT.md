# LabourLink job chat

Use updated clients for both roles. Older clients used private account documents for worker discovery and omitted bid IDs on decision notifications.

## Two-account check

1. Sign in on two devices or separate browser profiles and allow push alerts on each. Start the local sender as described in NOTIFICATIONS.md.
2. Post a job as the customer. Submit an offer as the worker. In My jobs → My bids open Chat. Send a message.
3. On the customer side check Alerts and My jobs → View bids → Chat. Check the unread badge before opening. The alert preview should contain no message text.
4. Open the thread. Check the worker sees a double check mark. Reply, accept the bid and continue the conversation in the assigned job.
5. Close the recipient app normally, send a message and tap its notification. After sign-in and role selection the same bid should open.
6. Complete the job. Both parties can read the history without a composer. A declined or cancelled offer also has read-only history.

Each bid has its own messages subcollection. Message writes include an alert with the same ID. Opening the thread marks displayed incoming messages and their corresponding alerts read. Marking an inbox alert read alone does not acknowledge reading the conversation. The newest 50 messages load first. Earlier messages can be requested.

## Local rule checks

Use a Firestore emulator on 127.0.0.1 port 8187 with project ID demo-labourlink. The tests clear only that emulator's demo data. From the repository root in PowerShell run

```powershell
npm.cmd install --prefix build/chat-rules --no-audit --no-fund firebase @firebase/rules-unit-testing
$env:NODE_PATH=(Resolve-Path build/chat-rules/node_modules).Path
node rules-tests/chat.cjs
```

The rules restrict account and device documents to their owners. Verified users can read public worker directory entries, job records and reviews. Keep private details out of job descriptions, public map pins and review comments. The sender uses privileged server credentials, so keep its key outside the repository.

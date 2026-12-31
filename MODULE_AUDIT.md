# LabourLink module audit · 16 December 2026

Scope covers the seven feasibility modules, SRS FR01–FR10 and thesis chapter 3 FR-01–FR-18. The thesis describes additional work. A code match indicates an implementation exists. Live acceptance requires separate customer and worker sessions.

| Thesis | Finding | Evidence or gap |
|---|---|---|
| FR-01–02 | Implemented in code | Firebase registration, verification, sign-in and password reset. Worker details follow role selection. Verify actual email delivery and first worker save. |
| FR-03 | Intentional difference | SessionRoleGate asks for a role on every login as requested. The thesis specifies routing to the stored role. Test suspension on a signed-in device. |
| FR-04 | Implemented in code | Profile editing includes skills, experience, bio, service pin and availability. Photos use encoded data in Firestore. The thesis names Firebase Storage. |
| FR-05 | Partial | Post job stores service, description, location, optional budget and preferred time. Separate job title and pre-acceptance editing missing. |
| FR-06 | Partial | Bid amount and message supported. Estimated time, pending edits and withdrawal missing. |
| FR-07 | Partial | Bid selection and rejection exist. Missing selectable comparison by rating, completed jobs and distance alongside amount. |
| FR-08 | Partial | Open, assigned, completed and cancelled supported. No recorded cancellation reason found. |
| FR-09 | Missing worker discovery controls | Available jobs are sorted by date. Add skill filtering, 5/10/20 km radius, map and nearest-first sorting. Nearby alerts alone do not cover this. |
| FR-10 | Partial | Customer map, list, distance, ratings and filters exist. Default is unrestricted radius with availability filter off. OpenStreetMap replaces Google Maps by user choice. |
| FR-11 | Partial | Weighted ranking, prior hires and personalized regression exist. Android includes preference.tflite with Dart fallback. No explicit completed-job count weight, top-five invitation flow or live inference verification. |
| FR-12 | Implemented with broader access | Bid participants may chat before assignment. Local emulator passed messaging, isolation, receipts and closed-history checks. |
| FR-13 | Partial | Push and unread inbox implemented. Complaint outcomes missing. Local sender was stopped during audit. Verify delivery with app closed. |
| FR-14 | Core logic implemented | One review per completed job, rating and optional text. Verify displayed averages on both accounts after submission. |
| FR-15 | Partial | Job histories exist. Missing full status filtering and review details across both roles. |
| FR-16 | Partial | Admin suspension and reactivation exist. Suspension retains open jobs and pending bids. |
| FR-17 | Missing | No admin category creation, rename or deactivation workflow found. |
| FR-18 | Missing | No job complaint submission, admin resolution or outcome alert found. |

## Acceptance checks

1. Use separate verified customer and worker accounts. Create a worker profile, reload and confirm public visibility. Set a pin and compare results against known distances.
2. Post a job, submit competing offers, accept one and verify the other closes. Confirm private chat access, then complete the job and verify read-only history and one review.
3. Run the notification sender on the trusted PC. With Android notifications enabled and the app closed normally, check delivery and deep links. Verify read alerts disappear.
4. Compare the approved report version with the requested role picker and OpenStreetMap decisions. Preserve the agreed exclusion of tutoring unless the supervisor requires it.
5. Verify the admin login after account recreation. Exercise block and unblock only with designated test users.

## Verification evidence

- Dart analysis reported no issues. The isolated Flutter rerun passed 54 tests with exit code 0 after concurrent runs encountered file-copy conflicts.
- Nine Node tests passed across the admin panel and notification sender.
- Firestore demo emulator passed profiles, bids, message isolation, receipts, assignment, closed history and reviews. This tests local rules only.
- Flutter reported a successful Android debug build. The combined shell command returned 1. The new APK was independently checked against its generated SHA-1 and matched. Installation and runtime remain unverified.
- No Android device or configured Android virtual device was detected. Live sign-in, GPS, two-account workflow and push delivery remain open.

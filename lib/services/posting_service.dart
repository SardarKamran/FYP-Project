import 'package:cloud_firestore/cloud_firestore.dart';
import '../bidding_time.dart';

const activeLimitMessage =
    'You have 3 active jobs. Complete or cancel a job, or wait for bidding to expire before posting again.';

bool usesJobSlot(JobData job) =>
    job['status'] == 'assigned' || (job['status'] == 'open' && !expired(job));

// The server validates the previous occupant and the new job in the same commit.
Future<void> postWithLimit(
    FirebaseFirestore db, String uid, JobData fields) async {
  final job = db.collection('jobs').doc();
  final slots = db.collection('users').doc(uid).collection('postingSlots');
  await db.runTransaction((tx) async {
    for (final key in ['0', '1', '2']) {
      final slot = slots.doc(key);
      final previous = (await tx.get(slot)).data()?['jobId'];
      if (previous is String) {
        final old = (await tx.get(db.collection('jobs').doc(previous))).data();
        if (old != null && usesJobSlot(old)) continue;
      }
      tx.set(slot, {'jobId': job.id});
      tx.set(job, {...fields, 'customerId': uid, 'slot': key});
      return;
    }
    throw StateError(activeLimitMessage);
  });
}

import 'package:cloud_firestore/cloud_firestore.dart';

const biddingOptions = {
  30: '30 minutes',
  60: '1 hour',
  120: '2 hours',
  360: '6 hours',
  720: '12 hours',
  1440: '24 hours'
};
typedef JobData = Map<String, dynamic>;

DateTime? deadline(JobData job, [int? minutes]) {
  final started = job['createdAt'];
  final duration = minutes ?? job['biddingMinutes'];
  if (started is! Timestamp ||
      duration is! int ||
      !biddingOptions.containsKey(duration)) {
    return null;
  }
  return started.toDate().add(Duration(minutes: duration));
}

bool expired(JobData job, [DateTime? now]) {
  if (job['status'] == 'expired') return true;
  final end = deadline(job);
  return job['status'] == 'open' &&
      end != null &&
      !end.isAfter(now ?? DateTime.now());
}

JobData currentJob(JobData job) => job['status'] == 'open' && expired(job)
    ? {
        ...job,
        'status': 'expired',
        'closedAt': Timestamp.fromDate(deadline(job)!)
      }
    : job;

bool canChangeDuration(JobData job, int minutes, DateTime now) {
  final old = job['biddingMinutes'];
  return job['status'] == 'open' &&
      old is int &&
      old != minutes &&
      !expired(job, now) &&
      (minutes > old || (job['bidRevision'] ?? 0) == 0) &&
      deadline(job, minutes)?.isAfter(now) == true;
}

Future<void> changeDuration(
    DocumentReference<JobData> ref, int minutes, String uid) async {
  final db = ref.firestore;
  final event = db.collection('deadlineChanges').doc();
  await db.runTransaction((tx) async {
    final job = (await tx.get(ref)).data();
    if (job == null ||
        job['customerId'] != uid ||
        !canChangeDuration(job, minutes, DateTime.now())) {
      throw StateError(
          'The job has changed. Check its latest deadline and bids.');
    }
    tx.update(ref, {'biddingMinutes': minutes, 'deadlineEvent': event.id});
    tx.set(event, {
      'jobId': ref.id,
      'minutes': minutes,
      'createdAt': FieldValue.serverTimestamp()
    });
  });
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../bid_policy.dart';

class BidService {
  final db = FirebaseFirestore.instance;
  // Submissions increment the job revision. A concurrent submission therefore
  // retries the job transaction, including this server query for legacy IDs.
  Future<void> closePending(Transaction tx, String jobId,
      {String? winner}) async {
    final rows = await db
        .collection('bids')
        .where('jobId', isEqualTo: jobId)
        .get(const GetOptions(source: Source.server));
    final pending = <DocumentSnapshot<BidData>>[];
    for (final row in rows.docs) {
      if (row.id == winner || row.data()['status'] != 'pending') continue;
      final current = await tx.get(row.reference);
      if (current.data()?['status'] == 'pending' &&
          current.data()?['jobId'] == jobId) {
        pending.add(current);
      }
    }
    for (final row in pending) {
      final rejected = winner != null;
      final status = rejected ? 'rejected' : 'cancelled';
      tx.update(row.reference,
          {'status': status, 'decidedAt': FieldValue.serverTimestamp()});
      final worker = row.data()?['workerId'];
      if (worker is String && worker.isNotEmpty) {
        notify(
            tx,
            worker,
            row.id,
            jobId,
            status,
            rejected
                ? 'Another offer was selected.'
                : 'The customer cancelled this request.');
      }
    }
  }

  void notify(Transaction tx, String worker, String bidId, String jobId,
      String status, String message) {
    tx.set(db.collection('notifications').doc(), {
      'userId': worker,
      'bidId': bidId,
      'jobId': jobId,
      'title': 'Bid $status',
      'message': message,
      'type': status,
      'read': false,
      'createdAt': FieldValue.serverTimestamp()
    });
  }

  Future<void> revise(String id, BidData previous,
      {String? amount, String? message}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final ref = db.collection('bids').doc(id);
    await db.runTransaction((tx) async {
      final bid = (await tx.get(ref)).data();
      final job =
          (await tx.get(db.collection('jobs').doc(previous['jobId']))).data();
      if (uid == null ||
          job == null ||
          bid == null ||
          !canRevise(uid, bid, job) ||
          bid['amount'] != previous['amount'] ||
          bid['message'] != previous['message']) {
        throw StateError(
            'This offer changed or bidding closed. Check My bids.');
      }
      if (amount == null) {
        tx.update(ref, {
          'status': 'withdrawn',
          'withdrawnAt': FieldValue.serverTimestamp()
        });
      } else {
        if (!validOffer(amount) || message == null || message.length > 1000) {
          throw StateError('Check the price and message.');
        }
        tx.update(ref, {
          'amount': amount,
          'message': message,
          'editedAt': FieldValue.serverTimestamp()
        });
      }
    });
  }

  Future<void> decide(String jobId, String id, bool accept, String quotedAmount,
      {String? quotedMessage}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final ref = db.collection('jobs').doc(jobId);
    final offer = db.collection('bids').doc(id);
    await db.runTransaction((tx) async {
      final job = (await tx.get(ref)).data();
      final bid = (await tx.get(offer)).data();
      if (job == null ||
          bid == null ||
          (quotedMessage != null && (bid['message'] ?? '') != quotedMessage) ||
          !canDecide(uid, jobId, job, bid, accept: accept) ||
          '${bid["amount"]}' != quotedAmount) {
        throw StateError(
            'Offer changed or job closed. Check the latest details.');
      }
      if (accept) {
        await closePending(tx, jobId, winner: id);
        tx.update(ref, {
          'status': 'assigned',
          'workerId': bid['workerId'],
          'workerName': bid['workerName'],
          'acceptedAmount': bid['amount'],
          'acceptedBidId': id,
          'assignedAt': FieldValue.serverTimestamp()
        });
      }
      final status = accept ? 'accepted' : 'rejected';
      tx.update(
          offer, {'status': status, 'decidedAt': FieldValue.serverTimestamp()});
      notify(tx, bid['workerId'], id, jobId, status,
          'Your offer for ${job["service"] ?? "this job"} was $status.');
    });
  }
}

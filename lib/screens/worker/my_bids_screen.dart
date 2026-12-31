import 'bid_actions.dart';
import '../common/bidding_clock.dart';
import '../common/job_chat.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../bid_policy.dart';
import '../../design.dart';

class MyBidsScreen extends StatelessWidget {
  const MyBidsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<BidData>>(
        stream: FirebaseFirestore.instance
            .collection('bids')
            .where('workerId', isEqualTo: uid)
            .snapshots(),
        builder: (context, s) {
          if (s.hasError) {
            return const Center(child: Text('Could not load your bids.'));
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = s.data!.docs.toList();
          if (docs.isEmpty) {
            return const Center(
                child: Text('No bids submitted yet', style: caption));
          }
          int time(BidData data) {
            final date = data['createdAt'];
            return date is Timestamp ? date.millisecondsSinceEpoch : 0;
          }

          docs.sort((a, b) => time(b.data()).compareTo(time(a.data())));
          return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, i) {
                final bid = docs[i].data();
                final id = bid['jobId'];
                if (id is! String || id.isEmpty) return const SizedBox.shrink();
                return StreamBuilder<DocumentSnapshot<BidData>>(
                    stream: FirebaseFirestore.instance
                        .collection('jobs')
                        .doc(id)
                        .snapshots(),
                    builder: (context, state) {
                      final job = state.data?.data();
                      return BiddingClock([if (job != null) job], (context) {
                        final status = bidOutcome(docs[i].id, bid, job ?? {});
                        return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 22),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (job != null && status == "pending")
                                    TimeLeft(job),
                                  Text(status.toUpperCase(),
                                      style: caption.copyWith(
                                          color: status == 'accepted'
                                              ? lime
                                              : muted)),
                                  Text(
                                      job?['service'] ??
                                          bid['service'] ??
                                          'Service request',
                                      style: heading),
                                  Text('PKR ${bid["amount"]}',
                                      style: const TextStyle(fontSize: 18)),
                                  if (job != null)
                                    Text(
                                        '${job["location"] ?? ""} · Job ${currentJob(job)["status"]}',
                                        style: caption),
                                  if ((bid['message'] ?? '') != '')
                                    Text(bid['message'].toString(),
                                        style: caption),
                                  if (job != null && canRevise(uid, bid, job))
                                    BidActions(id: docs[i].id, bid: bid),
                                  ChatButton(docs[i].id)
                                ]));
                      });
                    });
              });
        });
  }
}

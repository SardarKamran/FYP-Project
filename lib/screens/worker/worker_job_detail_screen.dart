import 'bid_actions.dart';
import 'customer_history.dart';
import '../common/bidding_clock.dart';
import '../common/job_chat.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'place_bid_screen.dart';
import '../../design.dart';
import 'worker_style.dart';

class WorkerJobDetailScreen extends StatelessWidget {
  final String jobId;
  final bool mine;
  const WorkerJobDetailScreen(
      {super.key, required this.jobId, required this.mine});
  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Job details',
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('jobs')
              .doc(jobId)
              .snapshots(),
          builder: (context, s) {
            if (!s.hasError && !s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final job = s.data?.data();
            final uid = FirebaseAuth.instance.currentUser?.uid;
            if (job == null ||
                uid == null ||
                (mine && job['workerId'] != uid)) {
              return const Center(child: Text('Job unavailable'));
            }
            return BiddingClock([job], (context) {
              final visible = currentJob(job);
              return ListView(padding: const EdgeInsets.all(24), children: [
                Text(visible['status'].toString().toUpperCase(),
                    style: eyebrow),
                TimeLeft(visible),
                const SizedBox(height: 8),
                Text(job['service'] ?? 'Service request',
                    style: heading.copyWith(fontSize: 32)),
                if (job['customerId'] is String && job['customerId'] != uid)
                  CustomerHistory(
                      key: ValueKey(jobId),
                      customerId: job['customerId'],
                      jobId: jobId,
                      workerId: uid),
                const SizedBox(height: 12),
                Text(job['description'] ?? '',
                    style: const TextStyle(fontSize: 17, height: 1.5)),
                const SizedBox(height: 24),
                const Divider(),
                for (final field in {
                  'Service area': job['location'],
                  'Preferred time': job['preferredTime'],
                  mine ? 'Agreed price (PKR)' : 'Budget (PKR)':
                      mine ? job['acceptedAmount'] : job['budget']
                }.entries)
                  if ((field.value ?? '').toString().isNotEmpty)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(field.key, style: caption),
                        subtitle: Text(field.value.toString(),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 18))),
                if (!mine &&
                    visible['status'] == 'open' &&
                    job['customerId'] != uid)
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('bids')
                          .where('workerId', isEqualTo: uid)
                          .where('jobId', isEqualTo: jobId)
                          .limit(1)
                          .snapshots(),
                      builder: (context, bids) {
                        if (bids.hasError) {
                          return const Text('Unable to check your bid.');
                        }
                        if (!bids.hasData) {
                          return const LinearProgressIndicator();
                        }
                        if (bids.data!.docs.isNotEmpty) {
                          final bid = bids.data!.docs.first.data();
                          return Column(children: [
                            Text(
                                'Your bid: PKR ${bid["amount"]} · ${bid["status"]}',
                                style: const TextStyle(color: lime)),
                            if (bid['status'] == 'pending')
                              BidActions(
                                  id: bids.data!.docs.first.id, bid: bid),
                            ChatButton(bids.data!.docs.first.id)
                          ]);
                        }
                        return FilledButton(
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        PlaceBidScreen(jobId: jobId))),
                            child: const Text('Place bid'));
                      }),
                if (mine && job['acceptedBidId'] is String)
                  ChatButton(job['acceptedBidId']),
                if (job['status'] == 'assigned' && mine)
                  const Text(
                      'Your customer will confirm completion when the work is finished.',
                      style: caption)
              ]);
            });
          }));
}

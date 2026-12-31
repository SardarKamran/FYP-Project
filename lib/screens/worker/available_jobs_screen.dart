import 'nearby_jobs.dart';
import '../common/bidding_clock.dart';
import 'my_bids_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../worker_policy.dart';
import '../../design.dart';
import 'worker_job_detail_screen.dart';

class AssignedWork extends StatelessWidget {
  const AssignedWork({super.key});
  @override
  Widget build(BuildContext context) => const DefaultTabController(
      length: 3,
      child: Column(children: [
        TabBar(tabs: [
          Tab(text: 'Assigned'),
          Tab(text: 'My bids'),
          Tab(text: 'History')
        ]),
        Expanded(
            child: TabBarView(children: [
          AvailableJobsScreen(mine: true),
          MyBidsScreen(),
          AvailableJobsScreen(mine: true, history: true)
        ]))
      ]));
}

class AvailableJobsScreen extends StatelessWidget {
  final bool mine, history;
  const AvailableJobsScreen(
      {super.key, this.mine = false, this.history = false});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    final jobs = FirebaseFirestore.instance.collection('jobs');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: (mine
                ? jobs.where('workerId', isEqualTo: uid)
                : jobs.where('status', isEqualTo: 'open'))
            .snapshots(),
        builder: (context, s) {
          if (s.hasError) {
            return const Center(child: Text('Could not load jobs.'));
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return BiddingClock(s.data!.docs.map((d) => d.data()), (context) {
            final docs = s.data!.docs
                .where((d) => mine
                    ? matchesWork(d.data(), uid, history)
                    : !expired(d.data()) && d.data()['customerId'] != uid)
                .toList();
            int date(Map<String, dynamic> data) {
              final t = data['closedAt'] ?? data['createdAt'];
              return t is Timestamp ? t.millisecondsSinceEpoch : 0;
            }

            docs.sort((a, b) => date(b.data()).compareTo(date(a.data())));
            Widget tile(JobDoc doc, double? km) {
              final job = doc.data();
              final amount = job['acceptedAmount'] ?? job['budget'] ?? '';
              return InkWell(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => WorkerJobDetailScreen(
                              jobId: doc.id, mine: mine))),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                mine
                                    ? job['status'].toString().toUpperCase()
                                    : job['location'] ?? '',
                                style: caption.copyWith(
                                    color: lime,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: .35)),
                            const SizedBox(height: 6),
                            if (km != null)
                              Text('${distanceLabel(km)} away', style: caption),
                            Text(job['service'] ?? 'Service request',
                                style: heading),
                            const SizedBox(height: 5),
                            TimeLeft(job),
                            Text(job['description'] ?? '',
                                style: caption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 10),
                            Row(children: [
                              Expanded(
                                  child: Text(
                                      amount.toString().isEmpty
                                          ? 'Budget negotiable'
                                          : 'PKR $amount',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold))),
                              const Icon(Icons.arrow_outward_rounded,
                                  size: 20, color: muted)
                            ])
                          ])));
            }

            if (!mine) {
              return NearbyJobs(
                  key: ValueKey(uid), uid: uid, docs: docs, tile: tile);
            }
            if (docs.isEmpty) {
              return Center(
                  child: Text(
                      history
                          ? 'No completed or cancelled jobs'
                          : 'Accepted jobs will appear here',
                      style: caption));
            }
            return ListView.separated(
                key: PageStorageKey('jobs-$mine-$history'),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: docs.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) => tile(docs[i], null));
          });
        });
  }
}

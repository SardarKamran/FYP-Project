import '../common/bidding_clock.dart';
import '../common/job_chat.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../bid_policy.dart';
import '../../services/bid_service.dart';
import '../../design.dart';
import '../worker/worker_style.dart' show WorkerSurface;
import 'worker_detail_screen.dart';

class ViewBidsScreen extends StatefulWidget {
  final String jobId;
  const ViewBidsScreen({super.key, required this.jobId});
  @override
  State<ViewBidsScreen> createState() => _ViewBidsScreenState();
}

class _ViewBidsScreenState extends State<ViewBidsScreen> {
  final db = FirebaseFirestore.instance;
  late final jobStream = db.collection('jobs').doc(widget.jobId).snapshots();
  late final offers =
      db.collection('bids').where('jobId', isEqualTo: widget.jobId).snapshots();
  bool saving = false;
  Future<void> decide(String id, BidData bid, bool accept) async {
    final action = accept ? 'Accept' : 'Reject';
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('$action this offer?'),
                content: Text(
                    '${bid["workerName"] ?? "Worker"} · PKR ${bid["amount"]}\n\n${accept ? "This assigns the job and rejects all other pending offers." : "This worker cannot bid again on this request."}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Go back')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(action))
                ]));
    if (ok != true || !mounted) return;
    setState(() => saving = true);
    try {
      await BidService().decide(widget.jobId, id, accept, '${bid["amount"]}',
          quotedMessage: bid['message'] ?? '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(accept ? 'Job assigned' : 'Bid rejected')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is StateError
                ? e.message
                : 'Could not update bids. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Compare offers',
      child: StreamBuilder<DocumentSnapshot<BidData>>(
          stream: jobStream,
          builder: (context, s) {
            if (!s.hasError && !s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final raw = s.data?.data();
            return BiddingClock([if (raw != null) raw], (context) {
              final job = raw == null ? null : currentJob(raw);
              final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
              if (job == null || uid.isEmpty || job['customerId'] != uid) {
                return const Center(child: Text('Request unavailable'));
              }
              return StreamBuilder<QuerySnapshot<BidData>>(
                  stream: offers,
                  builder: (context, state) {
                    if (state.hasError) {
                      return const Center(
                          child: Text('Could not load offers.'));
                    }
                    if (!state.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = state.data!.docs.toList()
                      ..sort((a, b) => compareOffers(a.data(), b.data()));
                    return ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        itemCount: docs.length + 1,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 18),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(job['service'] ?? 'Service request',
                                          style: heading),
                                      Text(
                                          '${job["status"]} · ${docs.length} offers',
                                          style: caption),
                                      TimeLeft(job),
                                      if (job['status'] == 'open' &&
                                          deadline(job) != null)
                                        TextButton(
                                            onPressed: () => editDeadline(
                                                context, widget.jobId, job),
                                            child: const Text('Edit duration')),
                                      if ((job['budget'] ?? '') != '')
                                        Text('Budget: PKR ${job["budget"]}',
                                            style: caption),
                                      if (docs.isEmpty)
                                        const Text('No offers received.',
                                            style: caption)
                                      else
                                        const Text(
                                            'Pending offers first, lowest price first',
                                            style: caption),
                                      if (saving)
                                        const LinearProgressIndicator()
                                    ]));
                          }
                          final doc = docs[index - 1];
                          final bid = doc.data();
                          final status = bidOutcome(doc.id, bid, job);
                          return OfferRow(
                              bidId: doc.id,
                              bid: bid,
                              status: status,
                              onProfile: bid['workerId'] is String &&
                                      bid['workerId'] != ''
                                  ? () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => WorkerDetailScreen(
                                              workerId: bid['workerId'])))
                                  : null,
                              onAccept: !saving &&
                                      canDecide(uid, widget.jobId, job, bid,
                                          accept: true)
                                  ? () => decide(doc.id, bid, true)
                                  : null,
                              onReject: !saving &&
                                      canDecide(uid, widget.jobId, job, bid,
                                          accept: false)
                                  ? () => decide(doc.id, bid, false)
                                  : null);
                        });
                  });
            });
          }));
}

class OfferRow extends StatelessWidget {
  final String? bidId;
  final BidData bid;
  final String status;
  final VoidCallback? onProfile, onAccept, onReject;
  const OfferRow(
      {super.key,
      required this.bid,
      this.bidId,
      required this.status,
      this.onProfile,
      this.onAccept,
      this.onReject});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(status.toUpperCase(),
            style:
                caption.copyWith(color: status == 'accepted' ? lime : muted)),
        const SizedBox(height: 7),
        Text('PKR ${bid["amount"] ?? "—"}', style: heading),
        TextButton.icon(
            onPressed: onProfile,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.person_outline),
            label: Text(bid['workerName'] ?? 'Worker')),
        if ((bid['message'] ?? '') != '')
          Text(bid['message'].toString(), style: caption),
        const SizedBox(height: 12),
        Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (bidId != null) ChatButton(bidId!),
              if (status == 'pending')
                FilledButton(onPressed: onAccept, child: const Text('Accept')),
              if (status == 'pending')
                TextButton(onPressed: onReject, child: const Text('Reject'))
            ])
      ]));
}

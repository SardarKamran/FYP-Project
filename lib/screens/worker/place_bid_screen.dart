import '../common/bidding_clock.dart';
import '../../bid_policy.dart';
import '../../design.dart';
import 'worker_style.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PlaceBidScreen extends StatefulWidget {
  final String jobId;

  const PlaceBidScreen({
    super.key,
    required this.jobId,
  });

  @override
  State<PlaceBidScreen> createState() => _PlaceBidScreenState();
}

class _PlaceBidScreenState extends State<PlaceBidScreen> {
  final amountController = TextEditingController();

  final messageController = TextEditingController();

  bool loading = false;

  @override
  void dispose() {
    amountController.dispose();
    messageController.dispose();
    super.dispose();
  }

  String? error;
  Future<void> submitBid() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || loading) return;
    final price = amountController.text.trim(),
        details = messageController.text.trim();
    if (!validOffer(price)) {
      setState(() => error = 'Enter a positive amount in PKR.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final db = FirebaseFirestore.instance;
    final jobId = widget.jobId;
    final bid = db.collection('bids').doc('${jobId}_$uid');
    final note = db.collection('notifications').doc();
    try {
      final existing = await db
          .collection('bids')
          .where('workerId', isEqualTo: uid)
          .where('jobId', isEqualTo: jobId)
          .limit(1)
          .get(const GetOptions(source: Source.server));
      if (existing.docs.isNotEmpty) {
        throw StateError('You already submitted a bid.');
      }
      await db.runTransaction((tx) async {
        final job = (await tx.get(db.collection('jobs').doc(jobId))).data();
        if (job == null ||
            job['customerId'] == uid ||
            job['status'] != 'open' ||
            expired(job)) {
          throw StateError('This job is unavailable.');
        }
        final worker = (await tx.get(db.collection('users').doc(uid))).data();
        if (worker == null || worker['role'] != 'worker') {
          throw StateError('Please complete your worker profile.');
        }
        if ((await tx.get(bid)).exists) {
          throw StateError('You already submitted a bid.');
        }
        final name = worker['name'] ?? 'Worker';
        tx.update(db.collection('jobs').doc(jobId),
            {'bidRevision': FieldValue.increment(1)});
        tx.set(bid, {
          'service': job['service'],
          'jobId': jobId,
          'amount': price,
          'message': details,
          'workerId': uid,
          'workerName': name,
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp()
        });
        tx.set(note, {
          'userId': job['customerId'],
          'title': 'New Bid Received',
          'message': '$name placed a bid on your job',
          'type': 'bid',
          'jobId': jobId,
          'read': false,
          'createdAt': FieldValue.serverTimestamp()
        });
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bid submitted')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => error = e is StateError
            ? e.message
            : 'Could not submit your bid. Please retry.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Place bid',
      child: ListView(padding: const EdgeInsets.all(24), children: [
        const Text('Your offer', style: display),
        StreamBuilder<DocumentSnapshot<JobData>>(
            stream: FirebaseFirestore.instance
                .collection('jobs')
                .doc(widget.jobId)
                .snapshots(),
            builder: (context, s) {
              final job = s.data?.data() ?? <String, dynamic>{};
              return BiddingClock(
                  [job],
                  (_) => expired(job)
                      ? const Text('Bidding closed')
                      : TimeLeft(job));
            }),
        const SizedBox(height: 12),
        const Text(
            'Give the customer your price and a short note about the work.',
            style: caption),
        const SizedBox(height: 16),
        TextField(
            controller: amountController,
            enabled: !loading,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Price (PKR)')),
        const SizedBox(height: 18),
        TextField(
            controller: messageController,
            enabled: !loading,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(
                labelText: 'Message to customer (optional)')),
        const SizedBox(height: 20),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        FilledButton(
            onPressed: loading ? null : submitBid,
            child: Text(loading ? 'Sending...' : 'Submit bid'))
      ]));
}

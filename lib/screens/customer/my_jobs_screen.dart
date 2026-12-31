import '../common/report_button.dart';
import '../common/bidding_clock.dart';
import 'post_job_screen.dart';
import '../common/job_chat.dart';
import '../../design.dart';
import '../../review_policy.dart';
import 'review_screen.dart';
import '../../services/bid_service.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../customer_policy.dart';
import 'view_bids_screen.dart';

class JobsTitle extends StatelessWidget {
  const JobsTitle({super.key});

  @override
  Widget build(BuildContext context) => const Row(children: [
        SizedBox(width: 36),
        Expanded(
            child: Center(
                child: Text('My jobs',
                    textAlign: TextAlign.center, style: display))),
        Wordmark(compact: true)
      ]);
}

class MyJobsScreen extends StatelessWidget {
  final bool historyOnly;
  const MyJobsScreen({super.key, this.historyOnly = false});
  Future<void> close(BuildContext context,
      DocumentReference<Map<String, dynamic>> ref, String target) async {
    final complete = target == 'completed';
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title:
                    Text(complete ? 'Mark job complete?' : 'Cancel this job?'),
                content: Text(complete
                    ? 'Confirm that the worker has finished the service.'
                    : 'This closes the request. You cannot reopen it.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Go back')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(complete ? 'Complete' : 'Cancel job'))
                ]));
    if (ok != true || !context.mounted) return;
    final db = FirebaseFirestore.instance;
    final notice = db.collection('notifications').doc();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    try {
      final updated = await db.runTransaction<Map<String, dynamic>>((tx) async {
        final job = (await tx.get(ref)).data();
        if (job == null || !canCloseJob(uid, job, target)) {
          throw StateError('Job no longer available');
        }
        if (job['status'] == 'open') {
          await BidService().closePending(tx, ref.id);
        }
        tx.update(ref, {
          'status': target,
          'closedAt': FieldValue.serverTimestamp(),
          '${target}At': FieldValue.serverTimestamp()
        });
        final worker = job['workerId'];
        if (worker is String && worker.isNotEmpty) {
          tx.set(notice, {
            'userId': worker,
            'jobId': ref.id,
            'type': target,
            'title': 'Job $target',
            'message':
                'The customer marked ${job["service"] ?? "your job"} as $target.',
            'read': false,
            'createdAt': FieldValue.serverTimestamp()
          });
        }
        return {...job, 'status': target};
      });
      if (context.mounted && FirebaseAuth.instance.currentUser?.uid == uid) {
        if (complete &&
            mayReview(uid, updated, reviewed: false) &&
            ModalRoute.of(context)?.isCurrent == true) {
          openJobReview(context, ref.id, updated);
          return;
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Job $target')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Could not update this job. Check its status and your connection.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('jobs')
            .where('customerId', isEqualTo: uid)
            .snapshots(),
        builder: (context, state) {
          const style = TextStyle(color: Colors.white);
          if (state.hasError) {
            return const Center(
                child: Text('Could not load jobs.', style: style));
          }
          if (!state.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return BiddingClock(state.data!.docs.map((d) => d.data()), (context) {
            final docs = state.data!.docs
                .where((d) =>
                    !historyOnly || isClosed(currentJob(d.data())['status']))
                .toList();
            int time(Map<String, dynamic> j) {
              final t = j['closedAt'] ?? j['createdAt'];
              return t is Timestamp ? t.millisecondsSinceEpoch : 0;
            }

            docs.sort((a, b) => time(b.data()).compareTo(time(a.data())));
            if (docs.isEmpty) {
              return Center(
                  child: Text(
                      historyOnly
                          ? 'No completed or cancelled jobs'
                          : 'No jobs posted yet',
                      style: style));
            }
            return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
                        itemCount: docs.length + (historyOnly ? 0 : 1),
                        separatorBuilder: (_, i) => i == 0 && !historyOnly
                            ? const SizedBox.shrink()
                            : const Divider(),
                        itemBuilder: (_, i) {
                          if (!historyOnly && i == 0) {
                            return const Padding(
                                padding: EdgeInsets.only(top: 16, bottom: 4),
                                child: JobsTitle());
                          }
                          final doc = docs[i - (historyOnly ? 0 : 1)];
                          final job = currentJob(doc.data());
                          return JobRow(
                              key: ValueKey(doc.id),
                              job: job,
                              report: canReportWorker(job, uid)
                                  ? ReportButton(
                                      jobId: doc.id,
                                      reporterId: uid,
                                      reportedWorkerId: job['workerId'],
                                      workerName: job['workerName']?.toString())
                                  : null,
                              deadlineAction: job['status'] == 'expired'
                                  ? FilledButton(
                                      onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  PostJobScreen(repost: job))),
                                      child: const Text('Repost job'))
                                  : job['status'] == 'open' &&
                                          deadline(job) != null
                                      ? TextButton(
                                          onPressed: () => editDeadline(
                                              context, doc.id, job),
                                          child: const Text('Edit duration'))
                                      : null,
                              chat: job['acceptedBidId'] is String
                                  ? ChatButton(job['acceptedBidId'])
                                  : null,
                              review: mayReview(uid, job, reviewed: false)
                                  ? JobReview(jobId: doc.id, job: job)
                                  : null,
                              onBids: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          ViewBidsScreen(jobId: doc.id))),
                              onComplete: canCloseJob(uid, job, 'completed')
                                  ? () =>
                                      close(context, doc.reference, 'completed')
                                  : null,
                              onCancel: canCloseJob(uid, job, 'cancelled')
                                  ? () =>
                                      close(context, doc.reference, 'cancelled')
                                  : null);
                        })));
          });
        });
  }
}

class JobRow extends StatefulWidget {
  final Map<String, dynamic> job;
  final Widget? review, chat, deadlineAction, report;
  final VoidCallback onBids;
  final VoidCallback? onCancel, onComplete;
  const JobRow(
      {super.key,
      required this.job,
      required this.onBids,
      this.review,
      this.deadlineAction,
      this.report,
      this.chat,
      this.onCancel,
      this.onComplete});
  @override
  State<JobRow> createState() => _JobRowState();
}

class _JobRowState extends State<JobRow> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    String value(String key) => (job[key] ?? '').toString().trim();
    final status = value('status');
    final date = job['closedAt'] ?? job['createdAt'];
    final agreed = value('acceptedAmount');
    final price = agreed.isEmpty ? value('budget') : agreed;
    const accent = lime;

    final color = {
          'completed': accent,
          'assigned': const Color(0xff9DDBFF),
          'open': const Color(0xffFFD18A)
        }[status] ??
        muted;
    final details = [value('workerName'), value('location')]
        .where((s) => s.isNotEmpty)
        .join('  ·  ');
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: DefaultTextStyle(
            style: const TextStyle(
                fontFamily: "Roboto",
                color: Colors.white,
                fontSize: 15,
                height: 1.4),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(status.toUpperCase(),
                            style: TextStyle(
                                color: color,
                                fontSize: 12,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700)),
                        if (date is Timestamp)
                          Text(
                              '${job["closedAt"] == null ? "Posted" : "Closed"} ${MaterialLocalizations.of(context).formatMediumDate(date.toDate())}',
                              style:
                                  const TextStyle(color: muted, fontSize: 13))
                      ]),
                  TimeLeft(job),
                  const SizedBox(height: 6),
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(value('service'),
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -.4)),
                        if (price.isNotEmpty)
                          Text('${agreed.isEmpty ? "Budget " : ""}PKR $price',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600))
                      ]),
                  if (details.isNotEmpty)
                    Text(details, style: const TextStyle(color: muted)),
                  if (expanded) ...[
                    const SizedBox(height: 16),
                    Text(value('description')),
                    if (value('preferredTime').isNotEmpty)
                      Text('Preferred time: ${value("preferredTime")}',
                          style: const TextStyle(color: muted)),
                    if (agreed.isNotEmpty && value('budget').isNotEmpty)
                      Text('Original budget: PKR ${value("budget")}',
                          style: const TextStyle(color: muted)),
                    Wrap(spacing: 12, children: [
                      if (status != 'open')
                        TextButton(
                            onPressed: widget.onBids,
                            child: const Text('View bids',
                                style: TextStyle(color: accent))),
                      if (widget.onCancel != null)
                        TextButton(
                            onPressed: widget.onCancel,
                            child: const Text('Cancel job',
                                style: TextStyle(color: Color(0xffFFB4AB))))
                    ])
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (widget.deadlineAction != null)
                          widget.deadlineAction!,
                        if (widget.review != null) widget.review!,
                        if (widget.chat != null) widget.chat!,
                        if (widget.report != null) widget.report!,
                        if (status == 'open' || widget.onComplete != null)
                          FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: ink),
                              onPressed: status == 'open'
                                  ? widget.onBids
                                  : widget.onComplete,
                              child: Text(status == 'open'
                                  ? 'View bids'
                                  : 'Mark complete')),
                        TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: muted),
                            onPressed: () =>
                                setState(() => expanded = !expanded),
                            icon: Icon(expanded
                                ? Icons.expand_less
                                : Icons.expand_more),
                            label: Text(expanded ? 'Less' : 'Details'))
                      ])
                ])));
  }
}

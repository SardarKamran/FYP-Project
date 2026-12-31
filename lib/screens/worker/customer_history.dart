import '../common/report_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../design.dart';
import '../common/bidding_clock.dart';

String historySummary(Iterable<JobData> jobs) {
  int completed = 0, cancelled = 0, timedOut = 0;
  for (final job in jobs) {
    if (job['status'] == 'completed') completed++;
    if (job['status'] == 'cancelled') cancelled++;
    if (expired(job)) timedOut++;
  }
  return completed + cancelled + timedOut == 0
      ? 'No closed jobs yet'
      : '$completed completed · $cancelled cancelled · $timedOut expired';
}

class CustomerHistory extends StatelessWidget {
  const CustomerHistory(
      {super.key,
      required this.customerId,
      required this.jobId,
      required this.workerId,
      this.activity});
  final String customerId, jobId, workerId;
  final Stream<List<JobData>>? activity;

  void open(BuildContext context) {
    final history = activity ??
        FirebaseFirestore.instance
            .collection('jobs')
            .where('customerId', isEqualTo: customerId)
            .snapshots()
            .map((s) => s.docs
                .where((d) => d.id != jobId)
                .map((d) => d.data())
                .toList());
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => SafeArea(
            top: false,
            child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        const Expanded(
                            child: Text('Customer profile', style: heading)),
                        IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close))
                      ]),
                      const Text('Job history excluding this request',
                          style: caption),
                      const SizedBox(height: 16),
                      StreamBuilder<List<JobData>>(
                          stream: history,
                          builder: (_, snapshot) {
                            if (snapshot.hasError) {
                              return const Text(
                                  'History unavailable. You can still report this job.');
                            }
                            final jobs = snapshot.data;
                            if (jobs == null) {
                              return const LinearProgressIndicator();
                            }
                            return BiddingClock(jobs, (_) {
                              final counts = <String, int>{};
                              for (final job in jobs) {
                                final status =
                                    currentJob(job)['status']?.toString() ?? '';
                                counts[status] = (counts[status] ?? 0) + 1;
                              }
                              return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (jobs.isEmpty)
                                      const Text('No other jobs posted yet.'),
                                    for (final item in const {
                                      'completed': 'Completed',
                                      'cancelled': 'Cancelled',
                                      'expired': 'Expired',
                                      'assigned': 'Assigned',
                                      'open': 'Open'
                                    }.entries)
                                      Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 6),
                                          child: Row(children: [
                                            Expanded(child: Text(item.value)),
                                            Text('${counts[item.key] ?? 0}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold))
                                          ])),
                                  ]);
                            });
                          }),
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 16),
                      const Text('Before you bid', style: heading),
                      const SizedBox(height: 8),
                      const Text(
                          'A new account or cancelled jobs alone do not prove fraud. Watch for requests for advance payments, passwords or verification codes. Keep communication in LabourLink chat.',
                          style: caption),
                      Align(
                          alignment: Alignment.centerLeft,
                          child:
                              ReportButton(jobId: jobId, reporterId: workerId))
                    ]))));
  }

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, children: [
        TextButton.icon(
            onPressed: () => open(context),
            icon: const Icon(Icons.person_outline),
            label: const Text('View customer profile')),
        ReportButton(jobId: jobId, reporterId: workerId)
      ]);
}

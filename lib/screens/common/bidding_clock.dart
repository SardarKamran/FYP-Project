import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../bidding_time.dart';
import '../../design.dart';

export '../../bidding_time.dart';

// Refresh visible labels at minute boundaries and close exactly at the deadline.
class BiddingClock extends StatefulWidget {
  final Iterable<JobData> jobs;
  final WidgetBuilder builder;
  const BiddingClock(this.jobs, this.builder, {super.key});
  @override
  State<BiddingClock> createState() => _BiddingClockState();
}

class _BiddingClockState extends State<BiddingClock>
    with WidgetsBindingObserver {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    timer?.cancel();
    final now = DateTime.now();
    int? delay;
    for (final job in widget.jobs) {
      if (job['status'] != 'open') continue;
      final ms = deadline(job)?.difference(now).inMilliseconds;
      if (ms == null || ms < 0) continue;
      final next = (ms % 60000) + 1;
      if (delay == null || next < delay) delay = next;
    }
    if (delay != null) {
      timer = Timer(Duration(milliseconds: delay), () {
        if (mounted) setState(() {});
      });
    }
    return widget.builder(context);
  }
}

class TimeLeft extends StatelessWidget {
  final JobData job;
  const TimeLeft(this.job, {super.key});
  @override
  Widget build(BuildContext context) {
    final end = deadline(job);
    if (end == null || job['status'] != 'open') return const SizedBox.shrink();
    final minutes =
        (end.difference(DateTime.now()).inMilliseconds / 60000).ceil();
    final hours = minutes ~/ 60;
    final left = hours == 0 ? '$minutes min' : '${hours}h ${minutes % 60}m';
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
            minutes <= 0
                ? 'Bidding closed'
                : '$left left to bid · closes ${TimeOfDay.fromDateTime(end).format(context)}',
            style:
                caption.copyWith(color: minutes <= 15 ? Colors.amber : lime)));
  }
}

Future<void> editDeadline(BuildContext context, String id, JobData job) async {
  final now = DateTime.now();
  final options =
      biddingOptions.keys.where((m) => canChangeDuration(job, m, now));
  final selected = await showDialog<int>(
      context: context,
      builder: (ctx) =>
          SimpleDialog(title: const Text('Edit bidding duration'), children: [
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                    'Total time from posting · ${biddingOptions[job["biddingMinutes"]]} currently.'
                    '${(job["bidRevision"] ?? 0) > 0 ? " Bids received. Extensions only." : ""}',
                    style: caption)),
            if (options.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No other duration is available.')),
            for (final m in options)
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, m),
                  child: Text(
                      '${biddingOptions[m]} · ${TimeOfDay.fromDateTime(deadline(job, m)!).format(ctx)}')),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'))
          ]));
  if (selected == null || !context.mounted) return;
  String message = 'Bidding duration updated.';
  try {
    await changeDuration(FirebaseFirestore.instance.collection('jobs').doc(id),
        selected, job['customerId']);
  } catch (e) {
    message = e is StateError
        ? e.message
        : 'Could not change the deadline. Check the job and retry.';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

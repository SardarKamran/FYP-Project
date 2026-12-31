import 'job_chat.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../customer/view_bids_screen.dart';
import '../customer/worker_detail_screen.dart';
import '../worker/worker_job_detail_screen.dart';
import '../../design.dart';
import '../worker/worker_style.dart';
import '../../services/push_service.dart';

typedef AlertDoc = QueryDocumentSnapshot<Map<String, dynamic>>;
Stream<QuerySnapshot<Map<String, dynamic>>> alerts(String uid) =>
    FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: uid)
        .where('read', isEqualTo: false)
        .snapshots();

class AlertIcon extends StatelessWidget {
  final Color? color;
  const AlertIcon({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final icon = Icon(Icons.notifications_none, color: color);
    if (uid == null) return icon;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: alerts(uid),
        builder: (context, s) {
          final count = s.data?.docs.length ?? 0;
          return Badge.count(
              count: count, isLabelVisible: count > 0, child: icon);
        });
  }
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool busy = false;
  final uid = FirebaseAuth.instance.currentUser?.uid;
  late var stream = alerts(uid!);
  Future<void> perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is StateError
                ? e.message
                : 'Could not update alerts. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> markAll(List<AlertDoc> pending) async {
    for (int i = 0; i < pending.length; i += 400) {
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in pending.skip(i).take(400)) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();
    }
  }

  Future<void> open(AlertDoc doc) async {
    final data = doc.data();
    await doc.reference.update({'read': true});
    if (!mounted || uid != FirebaseAuth.instance.currentUser?.uid) return;
    final target = alertDestination(data, uid!);

    if (target != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => target));
    } else {
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(data['title'] ?? 'Update'),
                  content: Text(data['message'] ?? ''),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'))
                  ]));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (uid == null) return const SizedBox.shrink();
    return WorkerSurface(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, s) {
              final docs = s.data?.docs.toList() ?? <AlertDoc>[];
              final count = docs.length;
              int time(AlertDoc d) {
                final t = d.data()['createdAt'];
                return t is Timestamp ? t.millisecondsSinceEpoch : 0;
              }

              docs.sort((a, b) => time(b).compareTo(time(a)));
              return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 60),
                  itemCount: docs.length + 1,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      child: Text('Unread ($count)',
                                          style:
                                              heading.copyWith(fontSize: 19))),
                                  TextButton(
                                      onPressed: count == 0 || busy
                                          ? null
                                          : () => perform(() => markAll(docs)),
                                      child: const Text('Mark all read'))
                                ]),
                            if (PushService.supported) const PushControl(),
                            if (busy ||
                                s.connectionState == ConnectionState.waiting)
                              const LinearProgressIndicator()
                            else if (s.hasError)
                              TextButton(
                                  onPressed: () =>
                                      setState(() => stream = alerts(uid!)),
                                  child: const Text(
                                      'Unable to load alerts. Retry'))
                            else if (docs.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 40),
                                  child: Text('You’re all caught up.',
                                      style: caption,
                                      textAlign: TextAlign.center))
                          ]);
                    }
                    final doc = docs[index - 1];
                    final data = doc.data();

                    return AlertRow(
                        key: ValueKey(doc.id),
                        data: data,
                        onOpen: () => perform(() => open(doc)),
                        onMarkRead: busy
                            ? null
                            : () => perform(
                                () => doc.reference.update({'read': true})));
                  });
            }));
  }
}

class AlertRow extends StatelessWidget {
  final Map<String, dynamic> data;

  final VoidCallback onOpen;
  final VoidCallback? onMarkRead;
  const AlertRow(
      {super.key,
      required this.data,
      required this.onOpen,
      required this.onMarkRead});
  @override
  Widget build(BuildContext context) {
    final date = data['createdAt'];
    final icon = {
          'bid': Icons.local_offer_outlined,
          'accepted': Icons.check_circle_outline,
          'completed': Icons.done_all,
          'cancelled': Icons.cancel_outlined,
          'rejected': Icons.remove_circle_outline,
          'chat': Icons.chat_bubble_outline_rounded,
          'review': Icons.star_outline
        }[data['type']] ??
        Icons.notifications_none;

    return InkWell(
        onTap: onOpen,
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                  padding: const EdgeInsets.only(top: 2, right: 14),
                  child: Icon(icon, color: lime, size: 22)),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(data['title'] ?? 'Update',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 17)),
                    const SizedBox(height: 5),
                    Text(data['message'] ?? '', style: caption),
                    if (date is Timestamp) ...[
                      const SizedBox(height: 8),
                      Text(
                          '${MaterialLocalizations.of(context).formatMediumDate(date.toDate())} · ${TimeOfDay.fromDateTime(date.toDate()).format(context)}',
                          style: caption.copyWith(fontSize: 12))
                    ]
                  ])),
              IconButton(
                  tooltip: 'Mark read',
                  icon: const Icon(Icons.mark_email_read_outlined,
                      color: lime, size: 21),
                  onPressed: onMarkRead)
            ])));
  }
}

Widget? alertDestination(Map<String, dynamic> data, String uid) {
  final id = data['jobId'];
  final type = data['type'];
  Widget? screen;
  if (type == 'chat') {
    final bidId = data['bidId'];
    if (bidId is String && bidId.isNotEmpty && !bidId.contains('/')) {
      return JobChat(bidId);
    }
    return null;
  }
  if (type == 'review') {
    screen = WorkerDetailScreen(workerId: uid);
  } else if (id is String && id.isNotEmpty && !id.contains('/')) {
    if (type == 'bid' || type == 'deadlineReminder') {
      screen = ViewBidsScreen(jobId: id);
    }
    if ([
      'deadlineChanged',
      'nearby',
      'accepted',
      'completed',
      'cancelled',
      'rejected'
    ].contains(type)) {
      screen = WorkerJobDetailScreen(
          jobId: id, mine: type == 'accepted' || type == 'completed');
    }
  }

  return screen;
}

Future<void> openDeviceAlert(String id, String user) async {
  final nav = PushService.navigator.currentState;
  if (nav == null) return;
  Widget? target;
  try {
    final ref = FirebaseFirestore.instance.collection('notifications').doc(id);
    final data = (await ref.get()).data();
    if (data != null && data['userId'] == user && PushService.uid == user) {
      target = alertDestination(data, user);
      if (data['read'] != true) {
        unawaited(ref.update({'read': true}).catchError((Object _) {}));
      }
    }
  } catch (_) {
    // Deleted or inaccessible alerts fall back to the authenticated inbox.
  }
  if (!nav.mounted ||
      PushService.uid != user ||
      PushService.readyUser != user) {
    return;
  }
  final screen = target;
  if (screen == null) {
    nav.pushNamed('/alerts');
  } else {
    nav.push(MaterialPageRoute(builder: (_) => screen));
  }
}

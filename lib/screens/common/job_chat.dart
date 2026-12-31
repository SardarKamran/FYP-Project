import 'bidding_clock.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import '../../design.dart';
import '../worker/worker_style.dart' show WorkerWidth;

typedef ChatData = Map<String, dynamic>;

bool chatActive(String id, ChatData bid, ChatData job) =>
    (bid['status'] == 'pending' && !expired(job) && job['status'] == 'open') ||
    (bid['status'] == 'accepted' &&
        job['status'] == 'assigned' &&
        job['workerId'] == bid['workerId'] &&
        (job['acceptedBidId'] ?? id) == id);

String? chatPartner(String uid, ChatData bid, ChatData job) {
  final customer = job['customerId'], worker = bid['workerId'];
  if (customer is! String ||
      worker is! String ||
      customer.isEmpty ||
      worker.isEmpty ||
      worker == customer) {
    return null;
  }
  return uid == worker
      ? customer
      : uid == customer
          ? worker
          : null;
}

class ChatButton extends StatelessWidget {
  final String bidId;
  const ChatButton(this.bidId, {super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    final unread = FirebaseFirestore.instance
        .collection('bids')
        .doc(bidId)
        .collection('messages')
        .where('recipientId', isEqualTo: uid)
        .where('read', isEqualTo: false);
    return StreamBuilder<QuerySnapshot<ChatData>>(
        stream: unread.snapshots(),
        builder: (context, snapshot) {
          final count = snapshot.data?.size ?? 0;
          return TextButton.icon(
            icon: Badge.count(
                count: count,
                isLabelVisible: count > 0,
                child: const Icon(Icons.chat_bubble_outline_rounded, size: 20)),
            label: const Text('Chat'),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => JobChat(bidId))),
          );
        });
  }
}

class JobChat extends StatefulWidget {
  final String bidId;
  const JobChat(this.bidId, {super.key});
  @override
  State<JobChat> createState() => _JobChatState();
}

class _JobChatState extends State<JobChat> with WidgetsBindingObserver {
  final db = FirebaseFirestore.instance;
  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  final input = TextEditingController();
  final scroll = ScrollController();
  late final offer = db.collection('bids').doc(widget.bidId);
  late final bidStream = offer.snapshots();
  late final messages = offer.collection('messages');
  int limit = 50;
  late var history =
      messages.orderBy('createdAt', descending: true).limit(limit).snapshots();
  final reading = <String>{};
  bool sending = false;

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
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void receipt(QueryDocumentSnapshot<ChatData> doc, BuildContext row) {
    if (doc.data()['recipientId'] != uid ||
        doc.data()['read'] == true ||
        reading.contains(doc.id)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !row.mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          !reading.add(doc.id)) {
        return;
      }
      try {
        final batch = db.batch();
        batch.update(doc.reference, {'read': true});
        batch
            .update(db.collection('notifications').doc(doc.id), {'read': true});
        await batch.commit();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not update read status.')));
        }
      } finally {
        reading.remove(doc.id);
      }
    });
  }

  Future<void> send(String recipient, String jobId) async {
    final text = input.text.trim();
    if (sending ||
        text.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }
    setState(() => sending = true);
    try {
      final message = messages.doc();
      final batch = db.batch();
      batch.set(message, {
        'senderId': uid,
        'recipientId': recipient,
        'text': text,
        'read': false,
        'createdAt': FieldValue.serverTimestamp()
      });
      batch.set(db.collection('notifications').doc(message.id), {
        'type': 'chat',
        'title': 'New message',
        'message': 'Open the conversation to reply.',
        'userId': recipient,
        'jobId': jobId,
        'bidId': widget.bidId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp()
      });
      await batch.commit();
      if (!mounted) return;
      input.clear();
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Message not sent. Check the job status and connection.')));
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget thread(ChatData bid, ChatData job, String recipient) {
    final active = chatActive(widget.bidId, bid, job);
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Text(
              '${job["service"]}  ·  PKR ${bid["amount"]}  ·  ${bid["workerId"] == uid ? "Customer" : bid["workerName"] ?? "Worker"}',
              textAlign: TextAlign.center,
              style: caption)),
      const Divider(),
      Expanded(
          child: StreamBuilder<QuerySnapshot<ChatData>>(
              stream: history,
              builder: (context, s) {
                if (s.hasError) {
                  return const Center(child: Text('Unable to load messages.'));
                }
                final docs = s.data?.docs;
                if (docs == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (docs.isEmpty) {
                  return Center(
                      child: Text(
                          active
                              ? 'Discuss the work, timing or price.'
                              : 'No messages.',
                          style: caption));
                }
                return ListView.builder(
                    controller: scroll,
                    reverse: true,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 16),
                    itemCount: docs.length + (docs.length == limit ? 1 : 0),
                    itemBuilder: (row, i) {
                      if (i == docs.length) {
                        return TextButton(
                            onPressed: () => setState(() {
                                  limit += 50;
                                  history = messages
                                      .orderBy('createdAt', descending: true)
                                      .limit(limit)
                                      .snapshots();
                                }),
                            child: const Text('Earlier messages'));
                      }
                      final doc = docs[i];
                      receipt(doc, row);
                      return ChatBubble(
                          key: ValueKey(doc.id),
                          data: doc.data(),
                          mine: doc.data()['senderId'] == uid);
                    });
              })),
      const Divider(),
      if (!active)
        const Padding(
            padding: EdgeInsets.all(18),
            child: Text('Conversation closed · Read only', style: caption))
      else
        Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                  child: TextField(
                      controller: input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      readOnly: sending,
                      decoration: const InputDecoration(
                          hintText: 'Message', counterText: ''))),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                  valueListenable: input,
                  builder: (_, value, child) => IconButton.filled(
                      tooltip: 'Send message',
                      onPressed: sending || value.text.trim().isEmpty
                          ? null
                          : () => send(recipient, bid['jobId']),
                      icon: sending
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded)))
            ]))
    ]);
  }

  @override
  Widget build(BuildContext context) {
    const unavailable = Center(child: Text('Conversation unavailable.'));
    const waiting = Center(child: CircularProgressIndicator());
    return Scaffold(
        appBar: AppBar(title: const Text('Job chat')),
        body: SafeArea(
            child: WorkerWidth(
                child: StreamBuilder<DocumentSnapshot<ChatData>>(
                    stream: bidStream,
                    builder: (context, s) {
                      if (s.hasError) return unavailable;
                      if (!s.hasData) return waiting;
                      final bid = s.data!.data();
                      if (bid == null || bid['jobId'] is! String) {
                        return unavailable;
                      }
                      return StreamBuilder<DocumentSnapshot<ChatData>>(
                          stream: db
                              .collection('jobs')
                              .doc(bid['jobId'])
                              .snapshots(),
                          builder: (context, state) {
                            if (state.hasError) return unavailable;
                            if (!state.hasData) return waiting;
                            final job = state.data!.data();
                            if (job == null) return unavailable;
                            final recipient = chatPartner(uid, bid, job);
                            return recipient == null
                                ? unavailable
                                : BiddingClock(
                                    [job], (_) => thread(bid, job, recipient));
                          });
                    }))));
  }
}

class ChatBubble extends StatelessWidget {
  final ChatData data;
  final bool mine;
  const ChatBubble({super.key, required this.data, required this.mine});
  @override
  Widget build(BuildContext context) {
    final stamp = data['createdAt'];
    final date = stamp is Timestamp ? stamp.toDate().toLocal() : null;
    final label = date == null
        ? 'Sending…'
        : '${MaterialLocalizations.of(context).formatShortDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
    final read = data['read'] == true;
    final color = mine ? ink : Colors.white;
    return Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: FractionallySizedBox(
            widthFactor: .82,
            child: Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 14),
                    decoration: BoxDecoration(
                        color: mine ? lime : surface,
                        borderRadius: BorderRadius.circular(18)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(data['text'],
                              style: TextStyle(
                                  color: color, fontSize: 16, height: 1.35)),
                          const SizedBox(height: 5),
                          Wrap(spacing: 6, children: [
                            Text(label,
                                style: TextStyle(
                                    fontSize: 11, color: mine ? ink : muted)),
                            if (mine && date != null)
                              Icon(read ? Icons.done_all : Icons.done,
                                  size: 16,
                                  color: ink,
                                  semanticLabel: read ? 'Read' : 'Sent')
                          ])
                        ])))));
  }
}

import '../common/worker_reviews.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../worker/worker_style.dart';

class WorkerDetailScreen extends StatelessWidget {
  final String workerId;
  const WorkerDetailScreen({super.key, required this.workerId});
  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Worker profile',
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('workers')
              .doc(workerId)
              .snapshots(),
          builder: (context, s) {
            if (!s.hasError && !s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = s.data?.data();
            if (data == null) {
              return const Center(child: Text('Worker unavailable'));
            }
            return ListView(
                padding: const EdgeInsets.all(24),
                children: [WorkerProfileOverview(workerId, data)]);
          }));
}

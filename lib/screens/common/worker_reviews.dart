import '../worker/worker_style.dart' show WorkerBio, WorkerStats;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../review_policy.dart';
import '../../design.dart';

class WorkerProfileOverview extends StatelessWidget {
  final String workerId;
  final Map<String, dynamic> data;
  final Widget? afterBio;
  const WorkerProfileOverview(this.workerId, this.data,
      {super.key, this.afterBio});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final completed = db
        .collection('jobs')
        .where('workerId', isEqualTo: workerId)
        .where('status', isEqualTo: 'completed')
        .snapshots()
        .map((snapshot) => snapshot.size);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      key: ValueKey(workerId),
      stream: db
          .collection('reviews')
          .where('workerId', isEqualTo: workerId)
          .snapshots(),
      builder: (context, snapshot) {
        final rows = snapshot.data?.docs
            .map((doc) => doc.data())
            .where((row) => validStars(row['rating']))
            .toList();
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StreamBuilder<int>(
                  stream: completed,
                  builder: (context, jobs) => WorkerBio(data,
                      stats: WorkerStats(
                          completed: jobs.data, reviews: rows?.length))),
              if (afterBio != null) afterBio!,
              if (snapshot.hasError)
                const Text('Ratings unavailable', style: caption)
              else if (rows != null)
                ReviewList(rows: rows),
            ]);
      },
    );
  }
}

class ReviewList extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final bool compact;
  const ReviewList({super.key, required this.rows, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final reviews = rows.where((row) => validStars(row['rating']));
    const star = Icon(Icons.star_rounded, color: Color(0xffFFD47F), size: 20);
    if (compact) {
      final summary = ratingSummary(reviews.map((r) => r['rating'] as int));
      return Row(children: [
        star,
        const SizedBox(width: 6),
        Expanded(child: Text(summary, style: caption))
      ]);
    }

    final ratings = <String, List<int>>{};
    for (final review in reviews) {
      final skill = review['service'];
      if (skill is! String || skill.trim().isEmpty) continue;
      (ratings[skill.trim()] ??= []).add(review['rating'] as int);
    }
    if (ratings.isEmpty) return const SizedBox.shrink();

    return Padding(
        padding: const EdgeInsets.only(top: 28),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Divider(),
          const SizedBox(height: 20),
          const Text('Ratings by skill', style: heading),
          const SizedBox(height: 8),
          for (final skill in ratings.keys.toList()..sort())
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Expanded(
                    child: Text(skill,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                star,
                const SizedBox(width: 6),
                Text('${average(ratings[skill]!)} / 5'),
              ]),
            ),
        ]));
  }

  String average(List<int> stars) {
    final total = stars.reduce((a, b) => a + b);
    return (total / stars.length).toStringAsFixed(1);
  }
}

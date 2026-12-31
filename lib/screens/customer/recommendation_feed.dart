import 'package:flutter/foundation.dart' show mapEquals;
import '../../preference_model.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../recommendation.dart';
import '../../review_policy.dart';
import '../../design.dart';

class RecommendationFeed extends StatefulWidget {
  final Map<String, Object?> experience;
  final String uid, skill;
  final Widget Function(Map<String, List<int>> ratings, Set<String> hired,
      Map<String, double> predictions, bool failed) builder;
  const RecommendationFeed(
      {super.key,
      required this.experience,
      required this.uid,
      required this.skill,
      required this.builder});
  @override
  State<RecommendationFeed> createState() => _RecommendationFeedState();
}

class _RecommendationFeedState extends State<RecommendationFeed> {
  final subscriptions = <StreamSubscription>[];
  final ratings = <String, List<int>>{};
  Set<String> hired = {};
  Map<String, RecordData> jobs = {};
  final reviews = <String, RecordData>{};
  Map<String, double> predictions = {};
  int revision = 0;
  void refit() {
    final ticket = ++revision;
    predictions = {};
    if (waiting != 0 || failed) return;
    final model = PreferenceModel.fit(
        uid: widget.uid,
        skill: widget.skill,
        jobs: jobs,
        reviews: reviews,
        experience: widget.experience);
    if (model == null) return;
    model.predict().then((result) {
      if (mounted && revision == ticket) setState(() => predictions = result);
    });
  }

  @override
  void didUpdateWidget(RecommendationFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(widget.experience, oldWidget.experience)) refit();
  }

  int waiting = 0;
  bool failed = false;
  void watch(Query<Map<String, dynamic>> query,
      void Function(Map<String, RecordData>) update) {
    waiting++;
    bool initial = true;
    void receive(Map<String, RecordData> rows, bool error) {
      if (!mounted) return;
      setState(() {
        if (initial) {
          waiting--;
          initial = false;
        }
        if (error) failed = true;
        update(rows);
        refit();
      });
    }

    subscriptions.add(query.snapshots().listen(
        (s) => receive({for (final d in s.docs) d.id: d.data()}, false),
        onError: (Object e) => receive({}, true)));
  }

  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    final workers = widget.experience.keys.toList()..sort();
    if (workers.isEmpty) return;
    watch(db.collection('jobs').where('customerId', isEqualTo: widget.uid),
        (records) {
      jobs = records;
      hired = priorHires(records.values, widget.uid, widget.skill);
    });
    for (int i = 0; i < workers.length; i += 30) {
      final ids = workers.skip(i).take(30).toList();
      watch(db.collection('reviews').where('workerId', whereIn: ids), (rows) {
        for (final id in ids) {
          ratings[id] = [];
        }
        reviews.removeWhere((_, row) => ids.contains(row['workerId']));
        reviews.addAll(rows);
        for (final row in rows.values) {
          if (row['service'] == widget.skill && validStars(row['rating'])) {
            ratings[row['workerId']]?.add(row['rating'] as int);
          }
        }
      });
    }
  }

  @override
  void dispose() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => waiting > 0
      ? const Center(child: CircularProgressIndicator())
      : widget.builder(ratings, hired, predictions, failed);
}

class ScoreDetails extends StatelessWidget {
  final MatchScore score;
  const ScoreDetails(this.score, {super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
      style:
          TextButton.styleFrom(foregroundColor: lime, padding: EdgeInsets.zero),
      icon: const Icon(Icons.insights_rounded, size: 18),
      label: Text(score.label),
      onPressed: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          backgroundColor: ink,
          useSafeArea: true,
          builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('MATCH BREAKDOWN', style: eyebrow),
                        const SizedBox(height: 8),
                        Text(score.label, style: display),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                            value: score.percent / 100,
                            color: lime,
                            backgroundColor: rule,
                            borderRadius: BorderRadius.circular(8),
                            minHeight: 6),
                        const SizedBox(height: 10),
                        Text(
                            'Points out of ${score.possible}. This score compares workers for your request.',
                            style: caption),
                        for (final entry in score.points.entries)
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(children: [
                                Expanded(child: Text(entry.key)),
                                Text(entry.value.toStringAsFixed(1),
                                    style: const TextStyle(color: lime))
                              ])),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                            score.possible == 80
                                ? 'Choose a location to include proximity.'
                                : 'Proximity earns up to 20 points, with 10 points at 5 km. No pin earns zero.',
                            style: caption),
                        Text(
                            score.points.containsKey('Personal fit')
                                ? 'Personal fit earns up to 15 points. It uses your ratings on completed jobs in this trade to learn how experience and other customers’ ratings relate to your preferences. Service ratings earn up to 10 points.'
                                : 'Service ratings earn up to 25 points. Personal fit starts after you rate at least three completed jobs with two different workers in this trade.',
                            style: caption),
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Close'))
                      ])))));
}

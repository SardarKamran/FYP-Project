import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../review_policy.dart';
import '../../services/review_service.dart';
import '../../design.dart';
import '../worker/worker_style.dart';

void openJobReview(
    BuildContext context, String jobId, Map<String, dynamic> job) {
  Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ReviewForm(
              worker: job['workerName'] ?? 'Your worker',
              service: job['service'] ?? 'Service',
              submit: (stars, comment) => ReviewService()
                  .submit(jobId, job['workerId'], stars, comment))));
}

class JobReview extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> job;
  const JobReview({super.key, required this.jobId, required this.job});
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('reviews')
              .doc(jobId)
              .snapshots(),
          builder: (context, s) {
            if (s.hasError) return const Text('Review unavailable');
            if (!s.hasData) return const LinearProgressIndicator();
            final review = s.data!.data();
            if (review?['hidden'] == true) {
              return const Text('Review hidden by moderator', style: caption);
            }
            if (review != null) {
              return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your rating: ${review["rating"]} / 5',
                            style: const TextStyle(
                                color: lime, fontWeight: FontWeight.bold)),
                        if ((review['comment'] ?? '') != '')
                          Text(review['comment'].toString())
                      ]));
            }
            return TextButton.icon(
                style: TextButton.styleFrom(
                    foregroundColor: lime, padding: EdgeInsets.zero),
                icon: const Icon(Icons.star_outline),
                label: const Text('Rate this service'),
                onPressed: () => openJobReview(context, jobId, job));
          });
}

class ReviewForm extends StatefulWidget {
  final String worker, service;
  final Future<void> Function(int, String) submit;
  const ReviewForm(
      {super.key,
      required this.worker,
      required this.service,
      required this.submit});
  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  final comment = TextEditingController();
  int stars = 0;
  bool saving = false;
  String? error;
  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (saving || stars == 0) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.submit(stars, comment.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Review published')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e is StateError
              ? e.message
              : 'Could not publish your review. Please retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Rate your service',
      child: ListView(padding: const EdgeInsets.all(22), children: [
        const Text('SERVICE REVIEW', style: eyebrow),
        const SizedBox(height: 10),
        Text(widget.worker, style: heading.copyWith(fontSize: 30)),
        Text(widget.service, style: caption),
        const SizedBox(height: 32),
        const Text('How was the work?', style: heading),
        const SizedBox(height: 12),
        Row(children: [
          for (int i = 1; i <= 5; i++)
            Flexible(
                child: IconButton(
                    tooltip: i == 1 ? '1 star' : '$i stars',
                    onPressed: saving ? null : () => setState(() => stars = i),
                    icon: Icon(
                        i <= stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: i <= stars ? const Color(0xffffd37c) : muted,
                        size: 30)))
        ]),
        Text(
            const [
              'Choose a rating',
              'Poor',
              'Fair',
              'Good',
              'Very good',
              'Excellent'
            ][stars],
            style: caption),
        const SizedBox(height: 24),
        TextField(
            controller: comment,
            enabled: !saving,
            maxLength: reviewLimit,
            minLines: 3,
            maxLines: 7,
            decoration: const InputDecoration(
                labelText: 'Your feedback (optional)',
                alignLabelWithHint: true)),
        const Text(
            'Your rating and comment will be public. Leave out personal details. You can submit once per job.',
            style: caption),
        const SizedBox(height: 20),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        FilledButton(
            onPressed: stars == 0 || saving ? null : send,
            child: Text(saving ? 'Publishing...' : 'Publish review'))
      ]));
}

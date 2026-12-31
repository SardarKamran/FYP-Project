import 'package:flutter/widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../review_policy.dart';

class ReviewService {
  final db = FirebaseFirestore.instance;
  Future<void> submit(
      String jobId, String workerId, int rating, String comment) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (!validStars(rating) || comment.trim().characters.length > reviewLimit) {
      throw StateError(
          'Choose a star rating and keep feedback within 500 characters.');
    }
    final ref = db.collection('reviews').doc(jobId);
    await db.runTransaction((tx) async {
      final job = (await tx.get(db.collection('jobs').doc(jobId))).data();
      final exists = (await tx.get(ref)).exists;
      if (exists) throw StateError('This job has already been reviewed.');
      if (!mayReview(uid, job, reviewed: exists) ||
          job?['workerId'] != workerId) {
        throw StateError('You can only review your own completed jobs.');
      }
      tx.set(db.collection('notifications').doc(), {
        'userId': workerId,
        'jobId': jobId,
        'type': 'review',
        'title': 'New review',
        'message': 'A customer rated your service $rating out of 5.',
        'read': false,
        'createdAt': FieldValue.serverTimestamp()
      });
      tx.set(ref, {
        'jobId': jobId,
        'workerId': workerId,
        'rating': rating,
        'comment': comment.trim(),
        'service': job?['service'] ?? 'Service',
        'createdAt': FieldValue.serverTimestamp()
      });
    });
  }
}

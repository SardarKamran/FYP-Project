import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/review_policy.dart';
import 'package:labour_app_android_studio/screens/customer/review_screen.dart';
import 'package:labour_app_android_studio/screens/common/worker_reviews.dart';

void main() {
  const job = {'customerId': 'c', 'workerId': 'w', 'status': 'completed'};
  test('Only owner of a completed job with a different worker may review once',
      () {
    expect(mayReview('c', job, reviewed: false), isTrue);
    expect(mayReview('c', job, reviewed: true), isFalse);
    expect(mayReview('w', job, reviewed: false), isFalse);
    expect(mayReview('c', null, reviewed: false), isFalse);
    for (final status in ['open', 'assigned', 'cancelled']) {
      expect(
          mayReview('c', {...job, 'status': status}, reviewed: false), isFalse);
    }
    for (final worker in ['', 'c', '  ']) {
      expect(mayReview('c', {...job, 'workerId': worker}, reviewed: false),
          isFalse);
    }
  });
  test('Only integer stars count toward the average', () {
    for (final value in [null, 0, 6, 3.5, '5']) {
      expect(validStars(value), isFalse);
    }
    expect(ratingSummary([]), 'No reviews yet');
    expect(ratingSummary([1]), '1.0 / 5 · 1 review');
    expect(ratingSummary([1, 5, 5, 0, 9]), '3.7 / 5 · 3 reviews');
  });
  testWidgets('Profile shows only one average per rated skill', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReviewList(rows: [
      {
        'service': 'Electrician',
        'rating': 5,
        'comment': 'Great work',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 13))
      },
      {'service': 'Electrician', 'rating': 4},
      {'service': 'Painter', 'rating': 3},
      {'service': 'Painter', 'rating': 9},
      {'rating': 5},
    ]))));
    expect(find.text('Electrician'), findsOneWidget);
    expect(find.text('4.5 / 5'), findsOneWidget);
    expect(find.text('Painter'), findsOneWidget);
    expect(find.text('3.0 / 5'), findsOneWidget);
    expect(find.byType(Text), findsNWidgets(5));
    expect(find.textContaining('Great work'), findsNothing);
    expect(find.textContaining('Dec'), findsNothing);
  });
  testWidgets('Rating is required and failed submissions preserve the comment',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: ReviewForm(
            worker: 'Sara',
            service: 'Painter',
            submit: (stars, text) async {
              calls.add('$stars:$text');
              throw StateError('Please retry');
            })));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    await tester.tap(find.byTooltip('4 stars'));
    await tester.pump();
    expect(find.text('Very good'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  On time  ');
    await tester.ensureVisible(find.text('Publish review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish review'));
    await tester.pumpAndSettle();
    expect(calls, ['4:On time']);
    expect(find.text('Please retry'), findsOneWidget);
    expect(find.text('  On time  '), findsOneWidget);
  });
}

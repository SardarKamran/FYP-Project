import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/bid_policy.dart';
import 'package:labour_app_android_studio/screens/common/bidding_clock.dart';
import 'package:labour_app_android_studio/screens/customer/post_job_screen.dart';

void main() {
  final start = DateTime.utc(2026);
  final job = <String, dynamic>{
    'status': 'open',
    'createdAt': Timestamp.fromDate(start),
    'biddingMinutes': 120
  };
  test('duration measured from posting and frozen at cutoff', () {
    expect(biddingOptions.keys, [30, 60, 120, 360, 720, 1440]);
    expect(canChangeDuration(job, 60, start), isTrue);
    expect(canChangeDuration(job, 30, start.add(const Duration(minutes: 31))),
        isFalse);
    expect(canChangeDuration({...job, 'bidRevision': 1}, 60, start), isFalse);
    expect(canChangeDuration({...job, 'bidRevision': 1}, 360, start), isTrue);
    final end = start.add(const Duration(hours: 2));
    expect(
        expired(job, end.subtract(const Duration(milliseconds: 1))), isFalse);
    expect(expired(job, end), isTrue);
    expect(canChangeDuration(job, 360, end), isFalse);
    expect(expired({...job, 'status': 'assigned'}, end), isFalse);
    expect(expired({'status': 'open', 'createdAt': job['createdAt']}, end),
        isFalse);
    expect(bidOutcome('b', {'status': 'pending'}, currentJob(job)), 'expired');
  });
  testWidgets('posting defaults to two hours and offers a shorter window',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: PostJobScreen()));
    final picker = find.byType(DropdownButtonFormField<int>);
    await tester.ensureVisible(picker);
    expect(
        tester.widget<DropdownButtonFormField<int>>(picker).initialValue, 120);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 minutes').last);
    await tester.pumpAndSettle();
    expect(
        tester.widget<DropdownButtonFormField<int>>(picker).initialValue, 30);
  });
}

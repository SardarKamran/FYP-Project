import 'package:labour_app_android_studio/screens/common/report_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/services/posting_service.dart';
import 'package:labour_app_android_studio/screens/worker/customer_history.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() {
  test('only hiring customer can report an assigned worker', () {
    final job = {'status': 'assigned', 'workerId': 'w', 'customerId': 'c'};
    expect(canReportWorker(job, 'c'), isTrue);
    expect(canReportWorker(job, 'x'), isFalse);
    expect(canReportWorker({...job, 'status': 'open'}, 'c'), isFalse);
    expect(
        canReportWorker({...job, 'status': 'cancelled', 'workerId': ''}, 'c'),
        isFalse);
  });
  testWidgets('worker complaint has its own reasons', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: ReportDialog(worker: true, workerName: 'Test worker'))));
    expect(find.text('Report worker'), findsOneWidget);
    await tester.tap(find.text('Choose a reason').first);
    await tester.pumpAndSettle();
    expect(find.text('Fake job'), findsNothing);
    await tester.tap(find.text('Worker did not arrive').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull);
  });
  test('count active work and separate cancellations from timed out jobs', () {
    final old = {
      'status': 'open',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
      'biddingMinutes': 30
    };
    expect(usesJobSlot(old), isFalse);
    expect(usesJobSlot({...old, 'status': 'assigned'}), isTrue);
    expect(usesJobSlot({'status': 'open'}), isTrue);
    expect(
        historySummary([
          old,
          {'status': 'completed'},
          {'status': 'cancelled'},
          {'status': 'open'}
        ]),
        '1 completed · 1 cancelled · 1 expired');
    expect(historySummary([]), 'No closed jobs yet');
  });
  testWidgets('report requires reason and handles a narrow phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ReportDialog())));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    await tester.tap(find.text('Choose a reason').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fake job').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull);
  });
}

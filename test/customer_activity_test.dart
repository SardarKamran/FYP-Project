import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/screens/worker/customer_history.dart';

void main() {
  testWidgets('customer profile is reachable and report opens on a small phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CustomerHistory(
                customerId: 'customer',
                workerId: 'worker',
                jobId: 'job',
                activity: Stream.value([
                  {'status': 'completed', 'description': 'private detail'},
                  {'status': 'cancelled'}
                ])))));
    expect(find.text('Report job'), findsOneWidget);
    await tester.tap(find.text('View customer profile'));
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('private detail'), findsNothing);
    final report = find.text('Report job').last;
    await tester.ensureVisible(report);
    await tester.pumpAndSettle();
    await tester.tap(report);
    await tester.pumpAndSettle();
    expect(find.text('Send report'), findsOneWidget);
  });
}

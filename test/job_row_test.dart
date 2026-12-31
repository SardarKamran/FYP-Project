import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/screens/customer/my_jobs_screen.dart';

void main() {
  testWidgets(
      'Finished job keeps rating visible and separates secondary details',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var opened = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      JobRow(job: const {
        'status': 'completed',
        'service': 'Electrician',
        'acceptedAmount': '1500',
        'budget': '1000',
        'description': 'Install switches'
      }, review: const Text('Rate this service'), onBids: () => opened = true)
    ]))));
    expect(find.text('Rate this service'), findsOneWidget);
    expect(find.text('PKR 1500'), findsOneWidget);
    expect(find.text('View bids'), findsNothing);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Original budget: PKR 1000'), findsOneWidget);
    await tester.tap(find.text('View bids'));
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });
}

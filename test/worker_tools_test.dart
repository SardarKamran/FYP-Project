import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/bid_policy.dart';
import 'package:labour_app_android_studio/screens/worker/nearby_jobs.dart';
import 'package:labour_app_android_studio/screens/worker/bid_actions.dart';

void main() {
  test('only the bidder can revise pending open bids', () {
    const bid = {'workerId': 'w', 'status': 'pending'};
    const job = {'status': 'open'};
    expect(canRevise('w', bid, job), isTrue);
    expect(canRevise('x', bid, job), isFalse);
    expect(canRevise('w', bid, {'status': 'assigned'}), isFalse);
    expect(canRevise('w', {...bid, 'status': 'withdrawn'}, job), isFalse);
  });
  test('distance boundaries and skills', () {
    for (final r in [5, 10, 20]) {
      expect(matchesJobSearch('Painter', {'Painter'}, true, r, r.toDouble()),
          isTrue);
      expect(
          matchesJobSearch('Painter', {'Painter'}, true, r, r + .01), isFalse);
      expect(matchesJobSearch('Painter', {'Painter'}, true, r, null), isFalse);
    }
    expect(matchesJobSearch('Painter', {'Mechanic'}, true, 0, 1), isFalse);
    expect(matchesJobSearch('Painter', {'Mechanic'}, false, 0, null), isTrue);
  });
  testWidgets('bid editor validates price and preserves note', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: EditOffer({'amount': '500', 'message': 'Available'}))));
    expect(find.text('Available'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '0');
    await tester.tap(find.text('Save bid'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a positive price'), findsOneWidget);
  });
}

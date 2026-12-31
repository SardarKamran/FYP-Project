import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/bid_policy.dart';
import 'package:labour_app_android_studio/screens/customer/view_bids_screen.dart';

void main() {
  const job = {'customerId': 'customer', 'status': 'open'};
  const bid = {
    'jobId': 'j',
    'workerId': 'worker',
    'workerName': 'Ali',
    'amount': '400',
    'status': 'pending'
  };
  test('Only the owner can accept a pending bid on this open job', () {
    expect(canDecide('customer', 'j', job, bid, accept: true), isTrue);
    expect(canDecide('other', 'j', job, bid, accept: true), isFalse);
    expect(canDecide('customer', 'other', job, bid, accept: true), isFalse);
    expect(
        canDecide('customer', 'j', job, {...bid, 'workerId': 'customer'},
            accept: true),
        isFalse);
    for (final status in ['assigned', 'completed', 'cancelled']) {
      expect(
          canDecide('customer', 'j', {...job, 'status': status}, bid,
              accept: true),
          isFalse);
    }
    for (final status in ['accepted', 'rejected', 'cancelled']) {
      expect(
          canDecide('customer', 'j', job, {...bid, 'status': status},
              accept: false),
          isFalse);
    }
  });
  test('Legacy offers resolve against the winning bid and cancellation', () {
    const assigned = {'status': 'assigned', 'acceptedBidId': 'a'};
    expect(bidOutcome('a', bid, assigned), 'accepted');
    expect(bidOutcome('b', bid, assigned), 'rejected');
    expect(bidOutcome('b', bid, {'status': 'cancelled'}), 'cancelled');
    expect(bidOutcome('a', bid, {'status': 'completed', 'workerId': 'worker'}),
        'accepted');
  });
  test('Sort prices numerically with decided bids last', () {
    final offers = [
      {...bid, 'amount': '10', 'status': 'rejected'},
      {...bid, 'amount': '1200'},
      bid
    ];
    offers.sort(compareOffers);
    expect(offers.map((e) => e['amount']), ['400', '1200', '10']);
  });
  test('Invalid prices cannot win but may be rejected', () {
    for (final price in ['', '0', '-10', 'NaN', '1.123', 'free']) {
      final invalid = {...bid, 'amount': price};
      expect(canDecide('customer', 'j', job, invalid, accept: true), isFalse);
      expect(canDecide('customer', 'j', job, invalid, accept: false), isTrue);
    }
    expect(validOffer('123.50'), isTrue);
  });
  testWidgets('Customer actions only appear for pending offers',
      (tester) async {
    var accepted = false;
    Future<void> show(String status) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OfferRow(
                bid: bid,
                status: status,
                onAccept: () => accepted = true,
                onReject: () {}))));
    await show('pending');
    await tester.tap(find.text('Accept'));
    expect(accepted, isTrue);
    await show('accepted');
    expect(find.text('Accept'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    expect(find.text('PKR 400'), findsOneWidget);
  });
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/screens/common/job_chat.dart';
import 'package:labour_app_android_studio/screens/common/notification_screen.dart';

void main() {
  const bid = {'status': 'pending', 'workerId': 'worker'};
  const job = {'status': 'open', 'customerId': 'customer'};
  test('Only the two bid participants can reply', () {
    expect(chatPartner('customer', bid, job), 'worker');
    expect(chatPartner('worker', bid, job), 'customer');
    expect(chatPartner('other', bid, job), isNull);
    expect(chatActive('a', bid, job), isTrue);
    expect(chatActive('a', {...bid, 'status': 'rejected'}, job), isFalse);
    final assigned = {
      ...job,
      'workerId': 'worker',
      'acceptedBidId': 'a',
      'status': 'assigned'
    };
    final accepted = {...bid, 'status': 'accepted'};
    expect(chatActive('a', accepted, assigned), isTrue);
    expect(chatActive('b', accepted, assigned), isFalse);
    for (final status in ['completed', 'cancelled']) {
      expect(
          chatActive('a', accepted, {...assigned, 'status': status}), isFalse);
    }
  });
  test('Chat alerts open the matching bid', () {
    final page = alertDestination({'type': 'chat', 'bidId': 'bid123'}, 'worker')
        as JobChat;
    expect(page.bidId, 'bid123');
    expect(
        alertDestination({'type': 'chat', 'bidId': 'a/b'}, 'worker'), isNull);
  });
  testWidgets('Long messages wrap on phones and receipts reflect the recipient',
      (tester) async {
    for (final read in [false, true]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SizedBox(
                  width: 270,
                  child: ChatBubble(mine: true, data: {
                    'text': 'Can you visit tomorrow? ' * 5,
                    'createdAt': Timestamp.now(),
                    'read': read,
                  })))));
      expect(find.byIcon(read ? Icons.done_all : Icons.done), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}

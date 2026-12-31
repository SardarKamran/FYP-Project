import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/nearby.dart';
import 'package:labour_app_android_studio/recommendation.dart';
import 'package:labour_app_android_studio/screens/customer/recommendation_feed.dart';

void main() {
  NearbyWorker worker(String id,
          {double? km = 0,
          String experience = '10 years',
          String availability = 'Available'}) =>
      NearbyWorker(
          id,
          {
            'skills': ['Painter'],
            'experience': experience,
            'availability': availability
          },
          null,
          km);
  MatchScore score(NearbyWorker w, {bool distance = true}) =>
      scoreWorker(w, 'Painter', [5], {'a'}, useDistance: distance);
  test('Each factor contributes its declared weight', () {
    expect(score(worker('a')).percent, 100);
    expect(score(worker('b')).percent, 95);
    expect(score(worker('a', availability: 'Busy')).percent, 90);
    expect(score(worker('a', experience: 'New')).percent, 90);
    expect(score(worker('a', km: 5)).percent, 90);
    expect(score(worker('a', km: null)).percent, 80);
    expect(score(worker('a', km: null), distance: false).percent, 100);
    expect(
        scoreWorker(worker('a'), 'Cleaner', [], {}, useDistance: true).percent,
        40);
    expect(
        scoreWorker(worker('a'), 'Painter', [3, 5], {'a'}, useDistance: true)
            .percent,
        95);
  });
  test('History only counts own completed hires in the requested trade', () {
    const job = {
      'customerId': 'c',
      'workerId': 'a',
      'service': 'Painter',
      'status': 'completed'
    };
    expect(
        priorHires([
          job,
          job,
          {...job, 'workerId': 'b', 'status': 'cancelled'},
          {...job, 'workerId': 'd', 'customerId': 'other'},
          {...job, 'workerId': 'e', 'service': 'Cleaner'}
        ], 'c', 'Painter'),
        {'a'});
  });
  test('Months, decimal years and missing experience', () {
    expect(yearsOfExperience('18 months'), 1.5);
    expect(yearsOfExperience('2.5 years'), 2.5);
    expect(yearsOfExperience('6+ yrs'), 6);
    expect(yearsOfExperience(null), 0);
    expect(yearsOfExperience('-3'), 0);
  });
  test(
      'Personalized order preserves distance order on ties and leaves input intact',
      () {
    final people = [worker('b'), worker('c'), worker('a', km: 0.1)];
    final ranked = recommendedOrder(
        people, {for (final person in people) person.id: score(person)});
    expect(ranked.map((w) => w.id), ['a', 'b', 'c']);
    expect(people.first.id, 'b');
  });
  testWidgets('Score opens its point breakdown', (tester) async {
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ScoreDetails(score(worker('a'))))));
    await tester.tap(find.text('100% match'));
    await tester.pumpAndSettle();
    expect(find.text('Hired before for this service'), findsOneWidget);
    expect(find.text('Proximity'), findsOneWidget);
  });
}

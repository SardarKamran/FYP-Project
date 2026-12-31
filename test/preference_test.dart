import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/preference_model.dart';
import 'package:labour_app_android_studio/recommendation.dart';
import 'package:labour_app_android_studio/nearby.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PreferenceModel? fit(List<int> stars,
      {String customer = 'customer',
      String status = 'completed',
      String skill = 'Painter',
      bool same = false}) {
    String worker(int i) => same || i.isEven ? 'senior' : 'junior';
    return PreferenceModel.fit(uid: 'customer', skill: 'Painter', jobs: {
      for (int i = 0; i < stars.length; i++)
        '$i': {
          'customerId': customer,
          'status': status,
          'workerId': worker(i),
          'service': skill
        }
    }, reviews: {
      for (int i = 0; i < stars.length; i++)
        '$i': {
          'jobId': '$i',
          'rating': stars[i],
          'service': 'Painter',
          'workerId': worker(i)
        }
    }, experience: {
      'senior': '10 years',
      'junior': '0 years',
      'new': '8 years',
      'other': '2 years'
    });
  }

  test('Incomplete, unrelated and insufficient histories keep the baseline',
      () {
    expect(fit([1, 5]), isNull);
    expect(fit([1, 5, 4], same: true), isNull);
    expect(fit([1, 5, 4], customer: 'other'), isNull);
    expect(fit([1, 5, 4], status: 'cancelled'), isNull);
    expect(fit([1, 5, 4], skill: 'Tutor'), isNull);
    expect(fit([1, 5, 9]), isNull);
  });
  test('Opposite feedback reverses preferences for unseen profiles', () async {
    final a = await fit([5, 1, 5, 1])!.predict();
    final b = await fit([1, 5, 1, 5])!.predict();
    expect(a['new'], closeTo(3.8, 0.0001));
    expect(a['other'], closeTo(2.2, 0.0001));
    expect(b['new'], lessThan(b['other']!));
    expect(a['senior'], greaterThan(a['new']!));
    expect(a.values.every((v) => v >= 1 && v <= 5), isTrue);
  });
  test(
      'Personal fit replaces part of the rating weight without inflating totals',
      () {
    final w = NearbyWorker(
        'a',
        {
          'skills': ['Painter'],
          'experience': '10 years'
        },
        null,
        0);
    for (final gps in [true, false]) {
      final score = scoreWorker(w, 'Painter', [5], {'a'},
          useDistance: gps, personalStars: 5);
      expect(score.percent, 100);
      expect(score.points['Personal fit'], 15);
      expect(score.points['Customer ratings'], 10);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:labour_app_android_studio/nearby.dart';

void main() {
  const center = LatLng(34.15, 73.22);
  Map<String, dynamic> worker(double lat,
          {String availability = 'Available', String trade = 'Plumber'}) =>
      {
        'availability': availability,
        'skills': [trade],
        'servicePoint': GeoPoint(lat, 73.22)
      };
  final profiles = {
    'far': worker(34.23),
    'near': worker(34.16, availability: 'Busy'),
    'own': worker(34.15),
    'other': worker(34.15, trade: 'Painter'),
    'offline': worker(34.15, availability: 'Offline'),
    'incomplete': {...worker(34.15), 'workerProfileCompleted': false},
    'legacy': {
      'skills': ['Plumber'],
      'location': 'Abbottabad'
    },
  };
  test('Haversine handles identical coordinates, equator and longitude wrap',
      () {
    expect(distanceKm(center, center), 0);
    expect(distanceKm(const LatLng(0, 0), const LatLng(0, 1)),
        closeTo(111.195, 0.01));
    expect(distanceKm(const LatLng(0, 179.99), const LatLng(0, -179.99)),
        closeTo(2.224, 0.01));
  });
  test(
      'Closest first with unknown distances last and irrelevant workers removed',
      () {
    final result = rankWorkers(profiles, 'own', 'Plumber', center);
    expect(result.map((w) => w.id), ['near', 'far', 'legacy']);
    expect(result.first.km, closeTo(1.112, 0.001));
    expect(result.last.km, isNull);
    expect(withinRadius(result, 5).map((w) => w.id), ['near']);
    expect(withinRadius(result, 10).map((w) => w.id), ['near', 'far']);
    expect(withinRadius(result, 0), result);
  });
  test('Radius includes boundary but never uses rounded values or unknown pins',
      () {
    for (final radius in [5, 10, 20, 50]) {
      final items = [
        NearbyWorker('inside', {}, center, radius.toDouble()),
        NearbyWorker('outside', {}, center, radius + .001),
        NearbyWorker('missing', {}, null, null)
      ];
      expect(withinRadius(items, radius).single.id, 'inside');
    }
  });
  test('Available only and new search point update rankings', () {
    expect(
        rankWorkers(profiles, 'own', 'Plumber', center, availableOnly: true)
            .map((w) => w.id),
        ['far', 'legacy']);
    expect(
        rankWorkers(profiles, 'own', 'Plumber', const LatLng(34.231, 73.22))
            .first
            .id,
        'far');
  });
  test('No location does not invent distances', () {
    expect(
        rankWorkers(profiles, 'own', 'Plumber', null)
            .every((w) => w.km == null),
        isTrue);
    expect(servicePoint({'servicePoint': 'invalid'}), isNull);
  });
}

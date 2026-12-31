import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';
import 'worker_policy.dart';

LatLng? servicePoint(Map<String, dynamic> data) {
  final p = data['servicePoint'];
  if (p is! GeoPoint ||
      !p.latitude.isFinite ||
      !p.longitude.isFinite ||
      p.latitude.abs() > 90 ||
      p.longitude.abs() > 180) {
    return null;
  }
  return LatLng(p.latitude, p.longitude);
}

double distanceKm(LatLng a, LatLng b) {
  const rad = math.pi / 180;
  final dLat = (b.latitude - a.latitude) * rad;
  final dLon = (b.longitude - a.longitude) * rad;
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.latitude * rad) *
          math.cos(b.latitude * rad) *
          math.pow(math.sin(dLon / 2), 2);
  return 12742.0 * math.asin(math.sqrt(h.clamp(0, 1)));
}

String distanceLabel(double km) => km < 0.01
    ? '< 10 m'
    : km < 1
        ? '${(km * 1000).round()} m'
        : '${km.toStringAsFixed(1)} km';

class NearbyWorker {
  final String id;
  final Map<String, dynamic> data;
  final LatLng? point;
  final double? km;
  NearbyWorker(this.id, this.data, this.point, this.km);
}

List<NearbyWorker> rankWorkers(Map<String, Map<String, dynamic>> profiles,
    String viewer, String skill, LatLng? origin,
    {bool availableOnly = false}) {
  final result = <NearbyWorker>[];
  profiles.forEach((id, data) {
    if (!visibleWorker(id, viewer, data) || !skillsOf(data).contains(skill)) {
      return;
    }
    if (availableOnly && availability(data) != 'Available') return;
    final point = servicePoint(data);
    final km =
        origin != null && point != null ? distanceKm(origin, point) : null;

    result.add(NearbyWorker(id, data, point, km));
  });
  result.sort((a, b) {
    final byDistance =
        (a.km ?? double.infinity).compareTo(b.km ?? double.infinity);
    if (byDistance != 0) return byDistance;
    final byAvailability = availability(a.data).compareTo(availability(b.data));
    return byAvailability != 0 ? byAvailability : a.id.compareTo(b.id);
  });
  return result;
}

List<NearbyWorker> withinRadius(List<NearbyWorker> all, int radius) =>
    radius == 0
        ? all
        : all.where((w) => w.km != null && w.km! <= radius).toList();

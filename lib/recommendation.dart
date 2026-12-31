import 'nearby.dart';
import 'worker_policy.dart';

Set<String> priorHires(
    Iterable<Map<String, dynamic>> jobs, String uid, String skill) {
  return {
    for (final j in jobs)
      if (uid.isNotEmpty &&
          j['customerId'] == uid &&
          j['status'] == 'completed' &&
          j['service'] == skill &&
          j['workerId'] is String)
        j['workerId'] as String
  };
}

double yearsOfExperience(Object? raw) {
  final value = raw?.toString().trim().toLowerCase() ?? '';
  final match = RegExp(
          r'^(\d+(?:\.\d+)?)\s*\+?\s*(years?|yrs?|y|months?|mos?)?(?:\s+.*)?$')
      .firstMatch(value);
  if (match == null) return 0;
  final unit = match.group(2);
  if (unit == null && value.contains(RegExp(r'\s+[a-z]'))) return 0;
  final years = double.tryParse(match.group(1)!) ?? 0;
  return unit?.startsWith('mo') == true ? years / 12 : years;
}

class MatchScore {
  final Map<String, double> points;
  final int possible;
  MatchScore(this.points, this.possible);
  double get percent =>
      100 * points.values.fold<double>(0, (a, b) => a + b) / possible;
  String get label => '${percent.round()}% match';
}

MatchScore scoreWorker(
    NearbyWorker worker, String skill, List<int> ratings, Set<String> hired,
    {required bool useDistance, double? personalStars}) {
  final average =
      ratings.isEmpty ? null : ratings.reduce((a, b) => a + b) / ratings.length;
  final km = worker.km;
  final years = yearsOfExperience(worker.data['experience']);
  return MatchScore({
    'Service match': skillsOf(worker.data).contains(skill) ? 30 : 0,
    'Customer ratings':
        average == null ? 0 : average * (personalStars == null ? 5.0 : 2.0),
    if (personalStars != null) 'Personal fit': personalStars.clamp(1, 5) * 3.0,
    if (useDistance) 'Proximity': km == null ? 0 : 20 / (1 + km / 5),
    'Experience': years.clamp(0, 10).toDouble(),
    'Available now': availability(worker.data) == 'Available' ? 10 : 0,
    'Hired before for this service': hired.contains(worker.id) ? 5 : 0,
  }, useDistance ? 100 : 80);
}

List<NearbyWorker> recommendedOrder(
    List<NearbyWorker> workers, Map<String, MatchScore> scores) {
  // Preserve the original distance and availability order for tied scores.
  final order = {for (int i = 0; i < workers.length; i++) workers[i].id: i};
  return [...workers]..sort((a, b) {
      final diff = scores[b.id]!.percent.compareTo(scores[a.id]!.percent);
      return diff == 0 ? order[a.id]!.compareTo(order[b.id]!) : diff;
    });
}

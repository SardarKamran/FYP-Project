const reviewLimit = 500;

bool mayReview(String uid, Map<String, dynamic>? job,
    {required bool reviewed}) {
  final worker = job?['workerId'];
  return !reviewed &&
      uid.isNotEmpty &&
      job?['customerId'] == uid &&
      job?['status'] == 'completed' &&
      worker is String &&
      worker.trim().isNotEmpty &&
      worker != uid;
}

bool validStars(Object? value) => value is int && value >= 1 && value <= 5;
String ratingSummary(Iterable<int> scores) {
  final valid = scores.where(validStars).toList();
  if (valid.isEmpty) return 'No reviews yet';
  final mean = valid.reduce((a, b) => a + b) / valid.length;
  return '${mean.toStringAsFixed(1)} / 5 · ${valid.length} ${valid.length == 1 ? "review" : "reviews"}';
}

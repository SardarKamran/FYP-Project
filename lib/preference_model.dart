import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'recommendation.dart';
import 'review_policy.dart';

typedef RecordData = Map<String, dynamic>;

/// Ridge regression with an unpenalized intercept and two normalized features.
/// The feature matrix excludes the customer's own labels from public reputation.
class PreferenceModel {
  final List<double> weights;
  final Map<String, List<double>> features;
  final Map<String, List<int>> own;
  PreferenceModel._(this.weights, this.features, this.own);

  static PreferenceModel? fit({
    required String uid,
    required String skill,
    required Map<String, RecordData> jobs,
    required Map<String, RecordData> reviews,
    required Map<String, Object?> experience,
  }) {
    if (uid.isEmpty) return null;
    final own = <String, List<int>>{};
    final others = <String, List<int>>{};
    for (final entry in reviews.entries) {
      final row = entry.value;
      final worker = row['workerId'];
      if (worker is! String ||
          !experience.containsKey(worker) ||
          !validStars(row['rating']) ||
          row['service'] != skill ||
          row['jobId'] != entry.key) {
        continue;
      }
      final job = jobs[entry.key];
      if (job != null) {
        if (job['workerId'] != worker ||
            job['customerId'] != uid ||
            job['service'] != skill ||
            job['status'] != 'completed') {
          continue;
        }
        (own[worker] ??= []).add(row['rating'] as int);
      } else {
        (others[worker] ??= []).add(row['rating'] as int);
      }
    }
    final n = own.values.fold<int>(0, (count, items) => count + items.length);
    if (n < 3 || own.length < 2) return null;
    final features = <String, List<double>>{};
    for (final entry in experience.entries) {
      final ratings = others[entry.key] ?? const <int>[];
      // Two neutral observations stabilize profiles with very few ratings.
      final reputation = ratings.fold<double>(0, (sum, r) => sum + r - 3) /
          (ratings.length + 2) /
          2;
      features[entry.key] = [
        1,
        yearsOfExperience(entry.value).clamp(0, 10) / 5 - 1,
        reputation
      ];
    }
    double sx = 0, sy = 0, st = 0, xx = 0, yy = 0, xy = 0, xt = 0, yt = 0;
    for (final entry in own.entries) {
      final row = features[entry.key]!;
      final x = row[1], y = row[2];
      for (final t in entry.value) {
        sx += x;
        sy += y;
        st += t;
        xx += x * x;
        yy += y * y;
        xy += x * y;
        xt += x * t;
        yt += y * t;
      }
    }
    // Closed-form solution of the centered normal equations, lambda = 2.
    final a = xx - sx * sx / n + 2,
        b = xy - sx * sy / n,
        c = yy - sy * sy / n + 2;
    final d = xt - sx * st / n, e = yt - sy * st / n;
    final det = a * c - b * b;
    final wx = (d * c - b * e) / det, wy = (a * e - b * d) / det;
    return PreferenceModel._(
        [(st - wx * sx - wy * sy) / n, wx, wy], features, own);
  }

  Future<Map<String, double>> predict() async {
    final values = features.values.toList();
    List<double>? predictions;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final result = await const MethodChannel('labourlink/preference')
            .invokeMethod<Float64List>('predict', {
          'weights': Float64List.fromList(weights),
          'features': Float64List.fromList(values.expand((row) => row).toList())
        });
        if (result != null &&
            result.length == values.length &&
            result.every((v) => v.isFinite)) {
          predictions = result;
        }
      } on PlatformException catch (_) {
        debugPrint('Preference model using Dart inference');
      } on MissingPluginException catch (_) {
        debugPrint('Native preference model unavailable');
      }
    }
    final estimates = predictions ??
        [
          for (final row in values)
            weights[0] + weights[1] * row[1] + weights[2] * row[2]
        ];
    final result = <String, double>{};
    var i = 0;
    for (final id in features.keys) {
      final personal = own[id] ?? const <int>[];
      // Blend direct experience with a two-observation prior from the model.
      final estimate =
          (2 * estimates[i++] + personal.fold<int>(0, (a, b) => a + b)) /
              (2 + personal.length);
      result[id] = estimate.clamp(1, 5).toDouble();
    }
    return result;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../nearby.dart';
import '../../worker_policy.dart';
import '../common/location_picker.dart';
import '../../review_policy.dart';
import '../../recommendation.dart';
import 'recommendation_feed.dart';
import '../../design.dart';
import '../worker/worker_style.dart' show WorkerStatus, WorkerSurface;
import 'worker_detail_screen.dart';

class WorkerListScreen extends StatefulWidget {
  final String skill;
  const WorkerListScreen({super.key, required this.skill});
  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  late final workers = FirebaseFirestore.instance
      .collection('workers')
      .where('role', isEqualTo: 'worker')
      .where('skills', arrayContains: widget.skill)
      .snapshots();
  LatLng? origin;
  int radius = 0;
  bool? preferRecommended;
  bool availableOnly = false, locating = false, manual = false, map = false;
  String? error;
  int request = 0;
  @override
  void initState() {
    super.initState();
    checkPermission();
  }

  Future<void> checkPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (mounted &&
          request == 0 &&
          [LocationPermission.always, LocationPermission.whileInUse]
              .contains(permission)) {
        await locate();
      }
    } catch (_) {/* A manual pin remains available on unsupported browsers. */}
  }

  Future<void> locate() async {
    final current = ++request;
    setState(() {
      locating = true;
      error = null;
    });
    try {
      final p = await devicePoint();
      if (mounted && request == current) {
        setState(() {
          origin = p;
          manual = false;
        });
      }
    } catch (e) {
      if (mounted && request == current) {
        setState(() => error = locationError(e));
      }
    } finally {
      if (mounted && request == current) setState(() => locating = false);
    }
  }

  Future<void> choose() async {
    request++;
    setState(() => locating = false);
    final point = await Navigator.push<LatLng>(context,
        MaterialPageRoute(builder: (_) => LocationPicker(initial: origin)));
    if (mounted && point != null) {
      setState(() {
        origin = point;
        manual = true;
        error = null;
      });
    }
  }

  void profile(String id) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => WorkerDetailScreen(workerId: id)));
  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: widget.skill,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: workers,
          builder: (context, s) {
            if (s.hasError) {
              return const Center(
                  child:
                      Text('Unable to load workers. Check your connection.'));
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
            final profiles = {for (final d in s.data!.docs) d.id: d.data()};
            final all = rankWorkers(profiles, uid, widget.skill, origin,
                availableOnly: availableOnly);
            final filtered = withinRadius(all, radius);
            final ids = profiles.keys.toList()..sort();
            return RecommendationFeed(
                key: ValueKey([uid, widget.skill, ...ids].join('\u0000')),
                experience: {
                  for (final id in ids) id: profiles[id]!['experience']
                },
                uid: uid,
                skill: widget.skill,
                builder: (ratings, hired, predictions, failed) {
                  final recommended =
                      !failed && (preferRecommended ?? (origin == null));
                  final scores = {
                    for (final w in filtered)
                      w.id: scoreWorker(
                          w, widget.skill, ratings[w.id] ?? [], hired,
                          useDistance: origin != null,
                          personalStars: predictions[w.id])
                  };
                  final results = recommended
                      ? recommendedOrder(filtered, scores)
                      : filtered;
                  final pinned = results.where((w) => w.point != null).toList();
                  return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
                      itemCount: results.length + 1,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                    recommended
                                        ? 'Recommended for you'
                                        : origin == null
                                            ? 'Find workers near you'
                                            : manual
                                                ? 'Nearest to your pin'
                                                : 'Nearest to you',
                                    style: heading),
                                Text(
                                    origin == null
                                        ? 'Use your location or choose where you need the service.'
                                        : 'Straight-line distance to each worker’s service point.',
                                    style: caption),
                                Wrap(spacing: 12, children: [
                                  TextButton.icon(
                                      onPressed: locating ? null : locate,
                                      icon: const Icon(Icons.my_location),
                                      label: Text(locating
                                          ? 'Locating…'
                                          : 'Use my location')),
                                  TextButton.icon(
                                      onPressed: choose,
                                      icon: const Icon(Icons.pin_drop_outlined),
                                      label: Text(manual
                                          ? 'Move pin'
                                          : 'Choose on map'))
                                ]),
                                if (error != null)
                                  Text(error!,
                                      style: const TextStyle(
                                          color: Colors.orangeAccent)),
                                Wrap(
                                    spacing: 14,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (origin != null)
                                        DropdownButton<int>(
                                            value: radius,
                                            dropdownColor: ink,
                                            items: [
                                              for (final km in [
                                                0,
                                                5,
                                                10,
                                                20,
                                                50
                                              ])
                                                DropdownMenuItem(
                                                    value: km,
                                                    child: Text(km == 0
                                                        ? 'Any distance'
                                                        : 'Within $km km'))
                                            ],
                                            onChanged: (v) => setState(
                                                () => radius = v ?? 0)),
                                      TextButton.icon(
                                          onPressed: () => setState(() =>
                                              availableOnly = !availableOnly),
                                          icon: Icon(availableOnly
                                              ? Icons.check_circle
                                              : Icons.radio_button_unchecked),
                                          label: const Text('Available only')),
                                      if (origin != null)
                                        TextButton.icon(
                                            onPressed: () =>
                                                setState(() => map = !map),
                                            icon:
                                                const Icon(Icons.map_outlined),
                                            label: Text(
                                                map ? 'Hide map' : 'Show map'))
                                    ]),
                                if (failed)
                                  const Text(
                                      'Recommendations unavailable. Showing matching workers without scores.',
                                      style: caption),
                                if (!failed && origin != null)
                                  Wrap(spacing: 14, children: [
                                    for (final mode in [false, true])
                                      TextButton.icon(
                                          onPressed: () => setState(
                                              () => preferRecommended = mode),
                                          icon: Icon(
                                              recommended == mode
                                                  ? Icons.check_circle
                                                  : Icons.circle_outlined,
                                              size: 18),
                                          style: TextButton.styleFrom(
                                              foregroundColor:
                                                  recommended == mode
                                                      ? lime
                                                      : muted),
                                          label: Text(
                                              mode ? 'Recommended' : 'Nearest'))
                                  ]),
                                if (map && origin != null)
                                  SizedBox(
                                      height: 285,
                                      child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          child: ResultsMap(
                                              origin: origin!,
                                              workers: pinned,
                                              open: profile))),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: Text(
                                        results.isEmpty
                                            ? radius > 0
                                                ? 'No pinned workers within $radius km. Try a wider radius.'
                                                : 'No matching workers.'
                                            : recommended
                                                ? '${results.length} matches · Tap a score for details'
                                                : origin == null
                                                    ? '${results.length} matching profiles'
                                                    : pinned.isEmpty
                                                        ? 'No workers have shared a service pin yet.'
                                                        : '${pinned.length} with distance · closest first',
                                        style: caption)),
                                if (radius > 0 &&
                                    all.any((w) => w.point == null))
                                  const Text(
                                      'Workers without a pin are excluded from distance filters.',
                                      style: caption)
                              ]);
                        }
                        final w = results[i - 1];
                        final data = w.data;
                        return InkWell(
                            onTap: () => profile(w.id),
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 18),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 8,
                                          children: [
                                            Text(data['name'] ?? 'Worker',
                                                style: heading),
                                            if (origin != null)
                                              Text(
                                                  w.km == null
                                                      ? 'Distance unknown'
                                                      : distanceLabel(w.km!),
                                                  style: TextStyle(
                                                      color: w.km == null
                                                          ? muted
                                                          : lime,
                                                      fontWeight:
                                                          FontWeight.bold))
                                          ]),
                                      Text(
                                          [data['location'], data['experience']]
                                              .where(
                                                  (v) => v != null && v != '')
                                              .join('  ·  '),
                                          style: caption),
                                      const SizedBox(height: 12),
                                      WorkerStatus(availability(data)),
                                      Wrap(
                                          spacing: 16,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            if (!failed)
                                              Text(
                                                  ratingSummary(
                                                      ratings[w.id] ?? []),
                                                  style: caption),
                                            if (recommended)
                                              ScoreDetails(scores[w.id]!)
                                          ]),
                                      if (recommended && hired.contains(w.id))
                                        const Text(
                                            'You hired this worker before',
                                            style: caption)
                                    ])));
                      });
                });
          }));
}

class ResultsMap extends StatelessWidget {
  final LatLng origin;
  final List<NearbyWorker> workers;
  final ValueChanged<String> open;
  const ResultsMap(
      {super.key,
      required this.origin,
      required this.workers,
      required this.open});
  @override
  Widget build(BuildContext context) {
    final points = [origin, ...workers.map((w) => w.point!)];
    return StreetMap(
        key: ValueKey(points.join('|')),
        center: origin,
        fit: points.toSet().length > 1
            ? CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(42),
                maxZoom: 15)
            : null,
        markers: [
          for (final w in workers)
            Marker(
                point: w.point!,
                width: 46,
                height: 46,
                alignment: Alignment.topCenter,
                child: IconButton(
                    tooltip: '${w.data["name"]} · ${distanceLabel(w.km!)}',
                    onPressed: () => open(w.id),
                    icon: const Icon(Icons.location_on,
                        color: Color(0xffB32E38), size: 34))),
          centerPin(origin)
        ]);
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../nearby.dart';
import '../../worker_policy.dart';
import '../../design.dart';
import '../common/location_picker.dart';
import 'worker_job_detail_screen.dart';
export '../../nearby.dart' show distanceLabel;

typedef JobDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

bool matchesJobSearch(String service, Set<String> skills, bool matching,
        int radius, double? km) =>
    (!matching || skills.contains(service)) &&
    (radius == 0 || km != null && km <= radius);

class NearbyJobs extends StatefulWidget {
  final String uid;
  final List<JobDoc> docs;
  final Widget Function(JobDoc, double?) tile;
  const NearbyJobs(
      {super.key, required this.uid, required this.docs, required this.tile});
  @override
  State<NearbyJobs> createState() => _NearbyJobsState();
}

class _NearbyJobsState extends State<NearbyJobs> {
  late final profile = FirebaseFirestore.instance
      .collection('workers')
      .doc(widget.uid)
      .snapshots();
  LatLng? chosen;
  int radius = 0;
  bool map = false, matching = false;
  Future<void> locate(LatLng? initial) async {
    final point = await Navigator.push<LatLng>(context,
        MaterialPageRoute(builder: (_) => LocationPicker(initial: initial)));
    if (mounted && point != null) setState(() => chosen = point);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<
          DocumentSnapshot<Map<String, dynamic>>>(
      stream: profile,
      builder: (context, s) {
        final data = s.data?.data() ?? <String, dynamic>{};
        final skills = skillsOf(data).toSet();
        final origin = chosen ?? servicePoint(data);
        final distances = <String, double>{};
        final docs = widget.docs.where((d) {
          final job = d.data();
          final point = servicePoint(job);
          if (origin != null && point != null) {
            distances[d.id] = distanceKm(origin, point);
          }
          return matchesJobSearch(
              job['service'] ?? '', skills, matching, radius, distances[d.id]);
        }).toList();
        if (origin != null) {
          final order = {for (int i = 0; i < docs.length; i++) docs[i].id: i};
          docs.sort((a, b) {
            final byDistance = (distances[a.id] ?? double.infinity)
                .compareTo(distances[b.id] ?? double.infinity);
            return byDistance != 0
                ? byDistance
                : order[a.id]!.compareTo(order[b.id]!);
          });
        }
        final pins = docs.where((d) => distances.containsKey(d.id)).toList();
        final points = [
          if (origin != null) origin,
          ...pins.map((d) => servicePoint(d.data())!)
        ];
        return CustomScrollView(slivers: [
          SliverToBoxAdapter(
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: TextButton.icon(
                                  onPressed: () => locate(origin),
                                  icon: const Icon(Icons.my_location),
                                  label: Text(chosen != null
                                      ? 'Search location'
                                      : origin == null
                                          ? 'Set location'
                                          : 'Service location'))),
                          if (chosen != null)
                            IconButton(
                                tooltip: 'Reset location',
                                onPressed: () => setState(() => chosen = null),
                                icon: const Icon(Icons.restart_alt)),
                          IconButton(
                              tooltip: map ? 'Hide map' : 'Show map',
                              icon: Icon(map ? Icons.list : Icons.map_outlined),
                              onPressed: () async {
                                if (origin == null) {
                                  await locate(null);
                                  if (!mounted || chosen == null) return;
                                }
                                setState(() => map = !map);
                              })
                        ]),
                        Wrap(spacing: 8, children: [
                          for (final r in [0, 5, 10, 20])
                            ChoiceChip(
                                showCheckmark: false,
                                label: Text(r == 0 ? 'All' : '$r km'),
                                selected: radius == r,
                                onSelected: (_) async {
                                  if (r > 0 && origin == null) {
                                    await locate(null);
                                    if (!mounted || chosen == null) return;
                                  }
                                  setState(() => radius = r);
                                }),
                          FilterChip(
                              label: const Text('My skills'),
                              selected: matching,
                              onSelected: (v) => setState(() => matching = v))
                        ]),
                        const SizedBox(height: 8),
                        Text(
                            origin == null
                                ? 'Choose a location for distance filters.'
                                : '${docs.length} jobs · nearest first · straight-line distance',
                            style: caption),
                        if (origin != null &&
                            radius == 0 &&
                            pins.length < docs.length)
                          const Text(
                              'Jobs without pins appear last, in the list only.',
                              style: caption),
                        if (map && origin != null)
                          SizedBox(
                              height: 255,
                              child: StreetMap(
                                  key: ValueKey(points.join('|')),
                                  center: origin,
                                  fit: points.toSet().length > 1
                                      ? CameraFit.coordinates(
                                          coordinates: points,
                                          padding: const EdgeInsets.all(42),
                                          maxZoom: 15)
                                      : null,
                                  markers: [
                                    centerPin(origin),
                                    for (final d in pins)
                                      Marker(
                                          point: servicePoint(d.data())!,
                                          width: 48,
                                          height: 48,
                                          alignment: Alignment.topCenter,
                                          child: IconButton(
                                              tooltip:
                                                  '${d.data()["service"]} · ${distanceLabel(distances[d.id]!)}',
                                              onPressed: () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          WorkerJobDetailScreen(
                                                              jobId: d.id,
                                                              mine: false))),
                                              icon: const Icon(
                                                  Icons.location_on,
                                                  color: Color(0xffB32E38),
                                                  size: 34)))
                                  ])),
                        if (docs.isEmpty)
                          const Padding(
                              padding: EdgeInsets.symmetric(vertical: 22),
                              child: Text(
                                  'No matching open jobs. Try a wider search.',
                                  style: caption))
                      ]))),
          SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                  itemCount: docs.length,
                  itemBuilder: (_, i) => Column(children: [
                        const Divider(),
                        widget.tile(docs[i], distances[docs[i].id])
                      ])))
        ]);
      });
}

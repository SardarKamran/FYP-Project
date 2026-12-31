import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../design.dart';
import '../worker/worker_style.dart';

Future<LatLng> devicePoint() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError(
        'Location is off. Enable it or choose a point on the map.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw StateError(
        'Location blocked. Allow access in settings or select a point manually.');
  }
  if (permission == LocationPermission.denied) {
    throw StateError('Location access declined. Choose a point on the map.');
  }
  final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
  return LatLng(p.latitude, p.longitude);
}

String locationError(Object e) => e is StateError
    ? e.message
    : 'Location unavailable. Try again or select a point on the map.';

class StreetMap extends StatelessWidget {
  final LatLng? center;
  final MapController? controller;
  final ValueChanged<LatLng>? onTap;
  final List<Marker> markers;
  final CameraFit? fit;
  const StreetMap(
      {super.key,
      this.center,
      this.controller,
      this.onTap,
      this.markers = const [],
      this.fit});
  @override
  Widget build(BuildContext context) => FlutterMap(
          mapController: controller,
          options: MapOptions(
              initialCenter: center ?? const LatLng(30.4, 69.3),
              initialZoom: center == null ? 5 : 14,
              initialCameraFit: fit,
              minZoom: 2,
              maxZoom: 19,
              onTap: (_, p) => onTap?.call(p)),
          children: [
            TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.labour_app_android_studio',
                maxNativeZoom: 19),
            MarkerLayer(markers: markers),
            Align(
                alignment: Alignment.bottomRight,
                child: Material(
                    color: Colors.white,
                    child: InkWell(
                        onTap: () => launchUrl(Uri.parse(
                            'https://www.openstreetmap.org/copyright')),
                        child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: Text('© OpenStreetMap contributors',
                                style: TextStyle(
                                    color: Colors.black, fontSize: 12))))))
          ]);
}

Marker centerPin(LatLng p) => Marker(
    point: p,
    width: 26,
    height: 26,
    child: const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        child: Icon(Icons.circle, color: Colors.blue, size: 22)));

class LocationPicker extends StatefulWidget {
  final LatLng? initial;
  final bool worker, job;
  const LocationPicker(
      {super.key, this.initial, this.worker = false, this.job = false});
  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final controller = MapController();
  late LatLng? point = widget.initial;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> locate() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final p = await devicePoint();
      if (!mounted) return;
      setState(() => point = p);
      controller.move(p, 15);
    } catch (e) {
      if (mounted) setState(() => error = locationError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: widget.job
          ? 'Job area'
          : widget.worker
              ? 'Public service point'
              : 'Search location',
      child: Column(children: [
        Expanded(
            child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(22)),
                child: StreetMap(
                    controller: controller,
                    center: widget.initial,
                    markers: [if (point != null) centerPin(point!)],
                    onTap: (p) {
                      if (!busy) {
                        setState(() {
                          point = p;
                          error = null;
                        });
                      }
                    }))),
        Flexible(
            fit: FlexFit.loose,
            child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                child: Column(children: [
                  Text(point == null ? 'Choose a point' : 'Point selected',
                      style: heading.copyWith(fontSize: 19)),
                  const SizedBox(height: 6),
                  Text(
                      widget.worker
                          ? 'Tap a public landmark in your service area. Customers can see this pin when you save your profile.'
                          : widget.job
                              ? 'Choose a nearby public landmark. Workers can see this pin. Avoid sharing your home address.'
                              : 'Tap the map where you need help or use your device location.',
                      style: caption),
                  if (error != null)
                    Text(error!,
                        style: const TextStyle(color: Colors.orangeAccent)),
                  const SizedBox(height: 12),
                  Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        TextButton.icon(
                            onPressed: busy ? null : locate,
                            icon: const Icon(Icons.my_location),
                            label:
                                Text(busy ? 'Locating…' : 'Use my location')),
                        FilledButton(
                            onPressed: point == null || busy
                                ? null
                                : () => Navigator.pop(context, point),
                            child: const Text('Use this point'))
                      ])
                ])))
      ]));
}

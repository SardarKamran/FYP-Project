import '../../services/posting_service.dart';
import '../common/bidding_clock.dart';
import '../common/location_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../design.dart';
import '../worker/worker_style.dart' show WorkerSurface;
import '../../worker_policy.dart';
import '../../customer_policy.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PostJobScreen extends StatefulWidget {
  final JobData? repost;
  const PostJobScreen({super.key, this.repost});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final descriptionController = TextEditingController();

  final budgetController = TextEditingController();

  final locationController = TextEditingController();

  final timeController = TextEditingController();

  int minutes = 120;
  @override
  void initState() {
    super.initState();
    final old = widget.repost;
    if (old == null) return;
    selectedService = trades.contains(old['service']) ? old['service'] : null;
    descriptionController.text = old['description'] ?? '';
    budgetController.text = old['budget']?.toString() ?? '';
    locationController.text = old['location'] ?? '';
    final point = old['servicePoint'];
    if (point is GeoPoint) pin = LatLng(point.latitude, point.longitude);
  }

  bool posting = false;
  LatLng? pin;
  Future<void> selectPin() async {
    final point = await Navigator.push<LatLng>(
        context,
        MaterialPageRoute(
            builder: (_) => LocationPicker(initial: pin, job: true)));
    if (mounted && point != null) setState(() => pin = point);
  }

  String? selectedService;

  final List<String> services = trades;

  @override
  void dispose() {
    for (final c in [
      descriptionController,
      budgetController,
      locationController,
      timeController
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> postJob() async {
    User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    if (posting) return;
    if (!validBudget(budgetController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter a positive PKR budget or leave it blank.')));
      return;
    }
    if (selectedService == null ||
        descriptionController.text.trim().isEmpty ||
        locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill all required fields"),
        ),
      );

      return;
    }

    setState(() {
      posting = true;
    });

    try {
      await postWithLimit(FirebaseFirestore.instance, user.uid, {
        "customerId": user.uid,
        "service": selectedService,
        "description": descriptionController.text.trim(),
        "budget": budgetController.text.trim(),
        "location": locationController.text.trim(),
        "preferredTime": timeController.text.trim(),
        "status": "open",
        "biddingMinutes": minutes,
        if (pin != null)
          "servicePoint": GeoPoint(pin!.latitude, pin!.longitude),
        "createdAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Job Posted Successfully"),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is StateError && e.message == activeLimitMessage
              ? activeLimitMessage
              : 'Unable to post job. Please retry.'),
        ),
      );
    }

    setState(() {
      posting = false;
    });
  }

  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: 'Post a job',
      child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          children: [
            const Text('What do you need?', style: heading),
            const SizedBox(height: 8),
            const Text(
                'Choose a service and describe the work so workers can price their offers.',
                style: caption),
            const SizedBox(height: 24),
            DropdownButton<String>(
                value: selectedService,
                hint: const Text('Select service'),
                dropdownColor: surface,
                isExpanded: true,
                icon: const Icon(Icons.expand_more, color: lime),
                items: [
                  for (final service in services)
                    DropdownMenuItem(value: service, child: Text(service))
                ],
                onChanged: (value) => setState(() => selectedService = value)),
            const SizedBox(height: 12),
            TextField(
                controller: descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Description', alignLabelWithHint: true)),
            const SizedBox(height: 14),
            TextField(
                controller: locationController,
                decoration: const InputDecoration(
                    labelText: 'Location',
                    prefixIcon: Icon(Icons.location_on_outlined))),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.near_me_outlined, color: lime),
                title: Text(pin == null
                    ? 'Add public area pin (optional)'
                    : 'Change public area pin'),
                subtitle: Text(pin == null
                    ? 'Alert available workers with matching skills within 10 km.'
                    : 'Public pin · ${pin!.latitude.toStringAsFixed(4)}, ${pin!.longitude.toStringAsFixed(4)}'),
                onTap: posting ? null : selectPin,
                trailing: pin == null
                    ? null
                    : IconButton(
                        tooltip: 'Remove pin',
                        icon: const Icon(Icons.close),
                        onPressed:
                            posting ? null : () => setState(() => pin = null))),
            const SizedBox(height: 14),
            TextField(
                controller: budgetController,
                decoration: const InputDecoration(
                    labelText: 'Budget in PKR (optional)',
                    prefixIcon: Icon(Icons.payments_outlined))),
            const SizedBox(height: 14),
            TextField(
                controller: timeController,
                decoration: const InputDecoration(
                    labelText: 'Preferred time (optional)',
                    prefixIcon: Icon(Icons.schedule))),
            const SizedBox(height: 18),
            DropdownButtonFormField<int>(
                initialValue: minutes,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Bidding duration',
                    prefixIcon: Icon(Icons.timer_outlined),
                    helperText:
                        'Starts when you post. Reminder 15 min before closing.',
                    helperMaxLines: 3),
                items: [
                  for (final option in biddingOptions.entries)
                    DropdownMenuItem(
                        value: option.key, child: Text(option.value))
                ],
                onChanged:
                    posting ? null : (m) => setState(() => minutes = m!)),
            const SizedBox(height: 14),
            const Text('Up to 3 open or assigned jobs at a time.',
                style: caption),
            const SizedBox(height: 24),
            FilledButton.icon(
                onPressed: posting ? null : postJob,
                icon: const Icon(Icons.arrow_forward),
                iconAlignment: IconAlignment.end,
                label: Text(posting ? 'Posting…' : 'Post job'))
          ]));
}

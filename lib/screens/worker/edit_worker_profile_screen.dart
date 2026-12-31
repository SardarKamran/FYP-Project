import '../common/profile_photo.dart';
import 'package:latlong2/latlong.dart';
import '../../nearby.dart';
import '../common/location_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../services/database_service.dart';
import '../../worker_policy.dart';
import '../../design.dart';
import 'worker_style.dart';

class EditWorkerProfileScreen extends StatefulWidget {
  final bool register;
  const EditWorkerProfileScreen({super.key, this.register = false});
  @override
  State<EditWorkerProfileScreen> createState() =>
      _EditWorkerProfileScreenState();
}

class _EditWorkerProfileScreenState extends State<EditWorkerProfileScreen> {
  final uid = FirebaseAuth.instance.currentUser!.uid;
  late final load =
      FirebaseFirestore.instance.collection('users').doc(uid).get();
  @override
  Widget build(BuildContext context) => WorkerSurface(
      title: widget.register ? 'Become a worker' : 'Edit profile',
      child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: load,
          builder: (context, s) {
            if (s.hasError) {
              return const Center(
                  child: Text('Unable to load your profile. Reopen to retry.'));
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return WorkerForm(
                data: s.data!.data() ?? {},
                register: widget.register,
                onSave: (fields, skills, status, point) async {
                  if (FirebaseAuth.instance.currentUser?.uid != uid) {
                    throw StateError('Session changed');
                  }
                  Future<void> save() => DatabaseService().updateWorkerProfile(
                      uid: uid,
                      workerPhoto: fields['workerPhoto'],
                      name: fields['name']!,
                      age: fields['age']!,
                      experience: fields['experience']!,
                      location: fields['location']!,
                      about: fields['about']!,
                      skills: skills,
                      availability: status,
                      servicePoint: point == null
                          ? null
                          : GeoPoint(point.latitude, point.longitude));
                  await saveWorkerWithRetry(save, () async {
                    final user = FirebaseAuth.instance.currentUser;
                    if (user == null || user.uid != uid) {
                      throw StateError('Session changed');
                    }
                    await user.getIdToken(true);
                    if (FirebaseAuth.instance.currentUser?.uid != uid) {
                      throw StateError('Session changed');
                    }
                  });
                  if (context.mounted) Navigator.pop(context, true);
                });
          }));
}

// Rebuild the atomic batch once if the token predates email verification.
Future<void> saveWorkerWithRetry(
    Future<void> Function() save, Future<void> Function() refresh) async {
  try {
    await save();
  } on FirebaseException catch (e) {
    if (e.code != 'permission-denied') rethrow;
    await refresh();
    await save();
  }
}

class WorkerForm extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool register;
  final Future<void> Function(
      Map<String, String>, List<String>, String, LatLng?) onSave;
  const WorkerForm(
      {super.key,
      required this.data,
      required this.register,
      required this.onSave});
  @override
  State<WorkerForm> createState() => _WorkerFormState();
}

class _WorkerFormState extends State<WorkerForm> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  late final selected = skillsOf(widget.data).toSet();
  late LatLng? point = servicePoint(widget.data);
  Future<void> choosePoint() async {
    final selected = await Navigator.push<LatLng>(
        context,
        MaterialPageRoute(
            builder: (_) => LocationPicker(initial: point, worker: true)));
    if (mounted && selected != null) setState(() => point = selected);
  }

  late String status = availability(widget.data);
  bool saving = false, picking = false;
  String? error;
  Future<void> submit() async {
    if (saving) return;
    if (!form.currentState!.validate()) {
      setState(() => error = 'Check the highlighted fields above.');
      return;
    }
    if (selected.isEmpty) {
      setState(() => error = 'Select at least one skill.');
      return;
    }
    form.currentState!.save();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onSave(fields, selected.toList(), status, point);
    } catch (e) {
      if (mounted) {
        final code = e is FirebaseException ? e.code : e.runtimeType.toString();
        setState(() => error = switch (code) {
              'permission-denied' =>
                'Profile access denied. Check email verification and sign in again. (permission-denied)',
              'unauthenticated' ||
              'user-token-expired' ||
              'StateError' =>
                'Your session changed. Please sign in again.',
              'unavailable' ||
              'network-request-failed' =>
                'Check your internet connection and retry.',
              _ => 'Could not save your profile ($code). Please retry.',
            });
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
      key: form,
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 36),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ProfilePhotoEditor(
                name: widget.data['name']?.toString() ?? '',
                photo: fields['workerPhoto'] ??
                    widget.data['workerPhoto'] as String?,
                busy: picking,
                saving: saving,
                onBusy: (v) => setState(() => picking = v),
                onChanged: (v) => setState(() => fields['workerPhoto'] = v)),
            const SizedBox(height: 8),
            const Text('Your worker photo is visible to customers.',
                style: caption),
            const SizedBox(height: 22),
            const Text('Your details', style: heading),
            const SizedBox(height: 8),
            const Text(
                'Your name is shared with your customer profile. Age stays off your public profile.',
                style: caption),
            for (final entry in {
              'name': 'Full name',
              'age': 'Age in years',
              'location': 'Service area',
              'experience': 'Experience (e.g. 3 years)',
              'about': 'About you (optional)'
            }.entries)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextFormField(
                      initialValue: widget.data[entry.key]?.toString() ?? '',
                      enabled: !saving,
                      decoration: InputDecoration(labelText: entry.value),
                      maxLines: entry.key == 'about' ? 4 : 1,
                      minLines: 1,
                      keyboardType: entry.key == 'age'
                          ? TextInputType.number
                          : entry.key == 'about'
                              ? TextInputType.multiline
                              : TextInputType.text,
                      validator: (v) => workerFieldError(entry.key, v ?? ''),
                      onSaved: (v) => fields[entry.key] = v!.trim())),
            const SizedBox(height: 28),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on_outlined, color: lime),
                title: Text(point == null
                    ? 'Set public service pin'
                    : 'Change public service pin'),
                subtitle: Text(
                    point == null
                        ? 'Add a pin to appear in nearby searches.'
                        : '${point!.latitude.toStringAsFixed(4)}, ${point!.longitude.toStringAsFixed(4)} · Visible to customers after saving',
                    style: caption),
                onTap: saving ? null : choosePoint,
                trailing: point == null
                    ? const Icon(Icons.chevron_right)
                    : IconButton(
                        tooltip: 'Remove pin',
                        icon: const Icon(Icons.close),
                        onPressed: saving
                            ? null
                            : () => setState(() => point = null))),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 22),
            const Text('Skills', style: heading),
            const SizedBox(height: 8),
            const Text('Select all services you offer.', style: caption),
            for (final trade in {...trades, ...skillsOf(widget.data)})
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(trade),
                  selected: selected.contains(trade),
                  trailing: Icon(
                      selected.contains(trade) ? Icons.check : Icons.add,
                      color: selected.contains(trade) ? lime : muted),
                  onTap: saving
                      ? null
                      : () => setState(() {
                            if (!selected.add(trade)) selected.remove(trade);
                          })),
            const Divider(),
            const SizedBox(height: 18),
            const Text('Availability', style: heading),
            const SizedBox(height: 8),
            const Text(
                'Busy stays visible to customers. Offline hides you from search. Existing jobs stay accessible.',
                style: caption),
            for (final option in availabilityOptions)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: WorkerStatus(option),
                  selected: option == status,
                  trailing: option == status ? const Icon(Icons.check) : null,
                  onTap: saving ? null : () => setState(() => status = option)),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.redAccent)),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: saving || picking ? null : submit,
                child: Text(saving
                    ? 'Saving...'
                    : widget.register
                        ? 'Create worker profile'
                        : 'Save changes'))
          ])));
}

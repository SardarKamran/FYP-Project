import '../common/profile_photo.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../customer_policy.dart';
import '../common/switch_role_button.dart';
import 'my_jobs_screen.dart';
import '../../design.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, state) {
          if (state.hasError) {
            return const Center(
                child: Text('Unable to load profile',
                    style: TextStyle(color: Colors.white)));
          }
          if (!state.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = state.data!.data() ?? {};
          return ListView(padding: const EdgeInsets.all(20), children: [
            CustomerDetails(
                email: user.email ?? '',
                photo: data['customerPhoto'] as String?,
                key:
                    ValueKey([user.uid, data['name'], data['phone']].join('|')),
                name: data['name'] ?? '',
                phone: data['phone'] ?? '',
                onSave: (name, phone, photo) async {
                  final db = FirebaseFirestore.instance;
                  final batch = db.batch();
                  if (data['role'] == 'worker') {
                    batch.set(db.collection('workers').doc(user.uid),
                        {'name': name}, SetOptions(merge: true));
                  }
                  batch.set(
                      ref,
                      {
                        if (photo != null)
                          'customerPhoto':
                              photo.isEmpty ? FieldValue.delete() : photo,
                        'name': name,
                        'phone': phone,
                        'email': user.email,
                        'profileCompleted': true,
                        'updatedAt': FieldValue.serverTimestamp()
                      },
                      SetOptions(merge: true));
                  await batch.commit();
                }),
            TextButton.icon(
                icon: const Icon(Icons.history),
                label: const Text('Job history'),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Scaffold(
                            backgroundColor: ink,
                            appBar: AppBar(title: const Text('Job history')),
                            body: const MyJobsScreen(historyOnly: true))))),
            const SwitchRoleButton(),
            OutlinedButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                      context: context,
                      builder: (ctx) =>
                          AlertDialog(title: const Text('Sign out?'), actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Stay')),
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Sign out'))
                          ]));
                  if (yes == true) await FirebaseAuth.instance.signOut();
                },
                child: const Text('Sign out',
                    style: TextStyle(color: Colors.white)))
          ]);
        });
  }
}

class CustomerDetails extends StatefulWidget {
  final String name, phone, email;
  final String? photo;
  final Future<void> Function(String, String, String?) onSave;
  const CustomerDetails(
      {super.key,
      this.email = '',
      this.photo,
      required this.name,
      required this.phone,
      required this.onSave});
  @override
  State<CustomerDetails> createState() => _CustomerDetailsState();
}

class _CustomerDetailsState extends State<CustomerDetails> {
  late final name = TextEditingController(text: widget.name);
  late final phone = TextEditingController(text: widget.phone);
  bool saving = false, editing = false, picking = false;
  String? draft;
  String? error;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final problem = profileError(name.text, phone.text);
    setState(() {
      error = problem;
      saving = problem == null;
    });
    if (problem != null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSave(name.text.trim(), phone.text.trim(), draft);
      if (mounted) {
        setState(() {
          editing = false;
          draft = null;
        });
      }
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('Profile saved')));
      }
    } catch (e) {
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Could not save changes. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (editing)
          ProfilePhotoEditor(
              name: widget.name,
              photo: draft ?? widget.photo,
              busy: picking,
              saving: saving,
              onBusy: (v) => setState(() => picking = v),
              onChanged: (v) => setState(() => draft = v))
        else
          Align(
              alignment: Alignment.centerLeft,
              child: ProfilePhoto(name: widget.name, photo: widget.photo)),
        const SizedBox(height: 16),
        Text(widget.name, style: display),
        if (widget.email.isNotEmpty) Text(widget.email, style: caption),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 16),
        TextField(
            controller: name,
            enabled: editing && !saving,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_outline),
                labelText: 'Full name')),
        TextField(
            controller: phone,
            enabled: editing && !saving,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.phone_outlined),
                labelText: 'Phone number')),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        const SizedBox(height: 20),
        if (!editing)
          FilledButton(
              onPressed: () => setState(() => editing = true),
              child: const Text('Edit profile'))
        else
          Wrap(spacing: 10, children: [
            FilledButton(
                onPressed: saving || picking ? null : save,
                child: Text(saving ? 'Saving...' : 'Save changes')),
            TextButton(
                onPressed: saving || picking
                    ? null
                    : () => setState(() {
                          editing = false;
                          draft = null;
                          error = null;
                          name.text = widget.name;
                          phone.text = widget.phone;
                        }),
                child: const Text('Cancel'))
          ])
      ]));
}

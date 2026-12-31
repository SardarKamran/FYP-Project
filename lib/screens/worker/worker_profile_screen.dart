import '../common/worker_reviews.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../worker_policy.dart';
import '../common/switch_role_button.dart';
import 'edit_worker_profile_screen.dart';
import '../../design.dart';
import 'worker_style.dart';

class WorkerProfileScreen extends StatelessWidget {
  const WorkerProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, s) {
          if (s.hasError) {
            return const Center(child: Text('Could not load your profile.'));
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = s.data!.data() ?? {};
          return ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              children: [
                WorkerProfileOverview(
                  user.uid,
                  data,
                  afterBio: data['servicePoint'] != null
                      ? null
                      : ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.add_location_alt_outlined,
                              color: lime),
                          title: const Text('Appear in nearby searches'),
                          subtitle: const Text(
                              'Add a public service pin in Edit profile.'),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const EditWorkerProfileScreen()))),
                ),
                const SizedBox(height: 20),
                const Divider(),
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule),
                    title: const Text('Change availability'),
                    trailing: const Icon(Icons.expand_more),
                    onTap: () async {
                      final value = await showModalBottomSheet<String>(
                          context: context,
                          backgroundColor: ink,
                          showDragHandle: true,
                          builder: (ctx) => SafeArea(
                                  child: SingleChildScrollView(
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                    for (final option in availabilityOptions)
                                      ListTile(
                                          title: WorkerStatus(option),
                                          subtitle: Text({
                                            'Available': 'Ready for new work',
                                            'Busy': 'Visible in search as busy',
                                            'Offline':
                                                'Hidden from worker search'
                                          }[option]!),
                                          trailing: availability(data) == option
                                              ? const Icon(Icons.check,
                                                  color: lime)
                                              : null,
                                          onTap: () =>
                                              Navigator.pop(ctx, option))
                                  ]))));
                      if (value == null ||
                          value == availability(data) ||
                          !context.mounted) {
                        return;
                      }
                      try {
                        final db = FirebaseFirestore.instance;
                        final batch = db.batch();
                        batch.set(db.collection('workers').doc(user.uid),
                            {'availability': value}, SetOptions(merge: true));
                        batch.update(ref, {
                          'availability': value,
                          'updatedAt': FieldValue.serverTimestamp()
                        });
                        await batch.commit();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Unable to change availability.')));
                        }
                      }
                    }),
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Edit profile'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const EditWorkerProfileScreen()))),
                const Divider(),
                const SizedBox(height: 16),
                Text(user.email ?? '', style: caption),
                if (data['age'] != null)
                  Text('Age: ${data["age"]}', style: caption),
                const SwitchRoleButton(),
                TextButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                                  title: const Text('Sign out?'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Stay')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Sign out'))
                                  ]));
                      if (ok == true) await FirebaseAuth.instance.signOut();
                    },
                    child: const Text('Sign out',
                        style: TextStyle(color: Colors.white)))
              ]);
        });
  }
}

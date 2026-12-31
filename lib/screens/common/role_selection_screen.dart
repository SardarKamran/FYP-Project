import '../../design.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/database_service.dart';
import '../worker/become_worker_screen.dart';

class RoleSelectionScreen extends StatefulWidget {
  final VoidCallback? onSelected;
  const RoleSelectionScreen({super.key, this.onSelected});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  bool checkingWorker = false;

  Future<void> openCustomer() => select(false);
  Future<void> openWorker() => select(true);
  Future<void> select(bool worker) async {
    if (checkingWorker) return;
    setState(() => checkingWorker = true);
    try {
      final user = FirebaseAuth.instance.currentUser!;
      final db = DatabaseService();
      if (!worker) {
        await db.updateCustomerRole(user.uid);
      } else if (await db.hasWorkerProfile(user.uid)) {
        await db.changeActiveRole(uid: user.uid, role: 'worker');
      } else {
        if (!mounted) return;
        final completed = await Navigator.push<bool>(
            context,
            MaterialPageRoute<bool>(
                builder: (_) => const BecomeWorkerScreen()));
        if (completed != true) return;
      }
      if (mounted && FirebaseAuth.instance.currentUser?.uid == user.uid) {
        widget.onSelected?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not select role. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => checkingWorker = false);
    }
  }

  Future<void> logout() async {
    final confirm = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(title: const Text('Sign out?'), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Stay')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Sign out'))
            ]));
    if (confirm == true) await FirebaseAuth.instance.signOut();
  }

  Widget choice(
          IconData icon, String title, String hint, VoidCallback action) =>
      InkWell(
        onTap: checkingWorker ? null : action,
        hoverColor: const Color(0x0CD0FA72),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 4),
          child: Row(children: [
            CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xff253A39),
                child: Icon(icon, size: 27, color: lime)),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title, style: heading.copyWith(fontSize: 21)),
                  const SizedBox(height: 4),
                  Text(hint, style: caption),
                ])),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_rounded, color: lime, size: 22),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(children: [
                const FittedBox(fit: BoxFit.scaleDown, child: Wordmark()),
                const SizedBox(height: 8),
                SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .21)
                        .clamp(88.0, 166.0),
                    child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(fit: StackFit.expand, children: const [
                          ClipRect(child: CustomPaint(painter: Skyline())),
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [
                            ink,
                            Color(0x00101C2B),
                            Color(0x00101C2B),
                            ink
                          ], stops: [
                            0,
                            .3,
                            .86,
                            1
                          ]))),
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0x00101C2B), ink],
                                      stops: [.65, 1]))),
                        ]))),
                const SizedBox(height: 6),
                Text('Choose your role',
                    textAlign: TextAlign.center,
                    style: display.copyWith(fontSize: 30)),
                const SizedBox(height: 22),
                const Divider(height: 1),
                choice(Icons.person_search_outlined, 'Customer',
                    'Post a job and compare offers', openCustomer),
                const Divider(height: 1),
                choice(Icons.engineering_outlined, 'Worker',
                    'Find work and manage bids', openWorker),
                const Divider(height: 1),
                SizedBox(
                    height: 3,
                    child: checkingWorker
                        ? const LinearProgressIndicator()
                        : null),
                const SizedBox(height: 18),
                const Text('You can switch roles anytime from your profile.',
                    textAlign: TextAlign.center, style: caption),
                const SizedBox(height: 8),
                TextButton.icon(
                    onPressed: logout,
                    style: TextButton.styleFrom(foregroundColor: muted),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Sign out'))
              ]),
            ),
          ),
        )),
      );
}

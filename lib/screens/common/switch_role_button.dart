import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/database_service.dart';

class SwitchRoleButton extends StatelessWidget {
  const SwitchRoleButton({super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: const Color(0xffC8FF45)),
      icon: const Icon(Icons.swap_horiz),
      label: const Text('Switch role'),
      onPressed: () async {
        try {
          await DatabaseService().changeActiveRole(
              uid: FirebaseAuth.instance.currentUser!.uid, role: '');
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Could not switch roles. Please retry.')));
          }
        }
      });
}

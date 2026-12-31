import '../../design.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool busy = false;
  String? message;
  Future<void> verify(bool resend) async {
    setState(() => busy = true);
    try {
      final user = FirebaseAuth.instance.currentUser!;
      await user.reload();
      if (FirebaseAuth.instance.currentUser?.emailVerified == true) return;
      if (resend) await user.sendEmailVerification();
      message = resend
          ? 'Verification link sent.'
          : 'Still waiting for verification. Check your inbox and spam folder.';
    } on FirebaseAuthException catch (e) {
      message = e.message ?? 'Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FormPage(
          title: 'Check your inbox',
          subtitle:
              'Open the verification link sent to ${FirebaseAuth.instance.currentUser?.email ?? ""} and confirm below.',
          back: false,
          children: [
            if (message != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(message!)),
            FilledButton(
                onPressed: busy ? null : () => verify(false),
                child: const Text('Check verification')),
            TextButton(
                onPressed: busy ? null : () => verify(true),
                child: const Text('Resend email')),
            TextButton(
                onPressed: busy ? null : FirebaseAuth.instance.signOut,
                child: const Text('Back to login', style: caption))
          ]);
}

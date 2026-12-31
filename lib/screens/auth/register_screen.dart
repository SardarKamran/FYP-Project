import '../../design.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/database_service.dart';
import '../../customer_policy.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool loading = false;

  bool hidePassword = true;
  bool hideConfirmPassword = true;

  Future<void> registerUser() async {
    if (loading) return;
    final error = profileError(nameController.text, phoneController.text);
    if (error != null) {
      showMessage(error);
      return;
    }
    if (emailController.text.trim().isEmpty) {
      showMessage("Please enter your email");
      return;
    }

    if (passwordController.text.length < 6) {
      showMessage("Password must be at least 6 characters");

      return;
    }

    if (passwordController.text != confirmPasswordController.text) {
      showMessage("Passwords do not match");

      return;
    }

    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    try {
      setState(() {
        loading = true;
      });

      UserCredential credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      final user = credential.user!;
      try {
        await DatabaseService().createUserProfile(
            uid: user.uid, name: name, phone: phone, email: user.email!);
      } on FirebaseException {
        if (mounted) {
          showMessage(
              'Account created. Finish your profile after verification.');
        }
      }
      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        if (mounted) {
          showMessage('Use Resend email to request a verification link.');
        }
      }
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(e.message ?? 'Registration failed');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      nameController,
      phoneController,
      emailController,
      passwordController,
      confirmPasswordController
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FormPage(
          title: 'Create account',
          subtitle: 'One profile for hiring and finding work.',
          back: true,
          children: [
            TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: const Icon(Icons.person_outline),
                )),
            const SizedBox(height: 8),
            TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone number',
                  prefixIcon: const Icon(Icons.phone_outlined),
                )),
            const SizedBox(height: 8),
            TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email address',
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                )),
            const SizedBox(height: 8),
            TextField(
                controller: passwordController,
                obscureText: hidePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                      tooltip: hidePassword ? 'Show password' : 'Hide password',
                      onPressed: () =>
                          setState(() => hidePassword = !hidePassword),
                      icon: Icon(hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined)),
                )),
            const SizedBox(height: 8),
            TextField(
                controller: confirmPasswordController,
                obscureText: hideConfirmPassword,
                decoration: InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                      tooltip: hideConfirmPassword
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: () => setState(
                          () => hideConfirmPassword = !hideConfirmPassword),
                      icon: Icon(hideConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined)),
                )),
            const SizedBox(height: 8),
            const SizedBox(height: 20),
            FilledButton(
                onPressed: loading ? null : registerUser,
                child: Text(loading ? 'Creating account…' : 'Create account'))
          ]);
}

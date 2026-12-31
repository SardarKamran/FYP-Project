import 'services/push_service.dart';
import 'screens/common/notification_screen.dart';
import 'design.dart';
import 'screens/worker/worker_style.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/verify_email_screen.dart';
import 'customer_policy.dart';

import 'screens/common/role_selection_screen.dart';

import 'screens/customer/customer_home_screen.dart';

import 'screens/worker/worker_home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(
    const MyApp(),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    PushService.onOpen = openDeviceAlert;
    PushService.start();
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: PushService.navigator,
      scaffoldMessengerKey: PushService.messenger,
      routes: {
        '/alerts': (_) => const WorkerSurface(
            title: 'Notifications', child: NotificationScreen())
      },
      debugShowCheckedModeBanner: false,
      title: 'LabourLink',
      theme: labourTheme,
      home: const AuthChecker(),
    );
  }
}

class AuthChecker extends StatelessWidget {
  const AuthChecker({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, state) {
        if (state.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final user = state.data;
        if (user == null) return const LoginScreen();
        if (!user.emailVerified) return const VerifyEmailScreen();
        return SessionRoleGate(
            key: ValueKey(user.uid),
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .snapshots(),
                builder: (context, profile) {
                  if (profile.hasError) {
                    return Scaffold(
                        body: Center(
                            child: TextButton(
                                onPressed: FirebaseAuth.instance.signOut,
                                child: const Text(
                                    'Could not load account. Sign out and retry'))));
                  }
                  if (!profile.hasData) {
                    return const Scaffold(
                        body: Center(child: CircularProgressIndicator()));
                  }
                  switch (selectedRole(profile.data!.data() ?? {})) {
                    case 'customer':
                      return PushSession(
                          user: user.uid, child: const CustomerHomeScreen());
                    case 'worker':
                      return PushSession(
                          user: user.uid, child: const WorkerHomeScreen());
                    default:
                      return const RoleSelectionScreen();
                  }
                }));
      });
}

// Keep the choice local to this verified session. Profile updates must not
// reopen the picker, and a saved role must not skip it on the next login.
class SessionRoleGate extends StatefulWidget {
  final Widget child;
  const SessionRoleGate({super.key, required this.child});

  @override
  State<SessionRoleGate> createState() => _SessionRoleGateState();
}

class _SessionRoleGateState extends State<SessionRoleGate> {
  bool chosen = false;

  @override
  Widget build(BuildContext context) => chosen
      ? widget.child
      : RoleSelectionScreen(onSelected: () => setState(() => chosen = true));
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushService {
  static bool get supported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;
  static final navigator = GlobalKey<NavigatorState>();
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static final enabled = ValueNotifier(false);
  static final prefs = SharedPreferencesAsync();
  static String? get uid {
    final user = FirebaseAuth.instance.currentUser;
    return user?.emailVerified == true ? user?.uid : null;
  }

  static const webKey = String.fromEnvironment('FCM_WEB_VAPID_KEY',
      defaultValue:
          'BKl2zrPwPiL2iMPehxaS2pb6nt-wQwL9Zwqyw2i5J124qbQoJH8rpxY6_1JDdG2pSNK3HlbkH1zWEuo1lrqLyYs');
  static String? pending, readyUser;
  static Future<void> Function(String id, String user)? onOpen;

  static void open(Object? id) {
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      return;
    }
    pending = id;
    flush();
  }

  static void flush() {
    final user = readyUser;
    final id = pending;
    if (user == null || id == null || uid != user || onOpen == null) return;
    pending = null;
    unawaited(onOpen!(id, user));
  }

  static Future<void> start() async {
    if (!supported) return;
    if (kIsWeb) open(Uri.base.queryParameters['alert']);
    try {
      if (!await FirebaseMessaging.instance.isSupported()) return;
      if (!kIsWeb) {
        FirebaseMessaging.onMessageOpenedApp
            .listen((message) => open(message.data['alertId']));
        FirebaseMessaging.instance.onTokenRefresh
            .listen((token) => restore(token));
      }
      FirebaseMessaging.onMessage.listen((message) {
        if (uid != null && enabled.value) {
          messenger.currentState?.showSnackBar(SnackBar(
              content: Text(
                  message.notification?.body ?? 'New LabourLink notification'),
              action: SnackBarAction(
                  label: 'View',
                  onPressed: () => open(message.data['alertId']))));
        }
      });
      FirebaseAuth.instance.authStateChanges().listen((_) => restore());
      if (!kIsWeb) {
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) open(initial.data['alertId']);
      }
    } catch (_) {
      debugPrint('Push launch unavailable');
    }
  }

  static Future<void> restore([String? token]) async {
    final user = uid;
    enabled.value = false;
    try {
      final owner = await prefs.getString('pushOwner');
      if (owner == null || owner.isEmpty) return;
      if (owner != user) {
        await FirebaseMessaging.instance.deleteToken();
        await prefs.remove('pushOwner');
        return;
      }
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.authorized &&
          user != null &&
          uid == user) {
        await register(user, token);
      }
    } catch (_) {
      debugPrint('Could not restore push registration');
    }
  }

  static Future<void> register(String user, [String? refreshed]) async {
    final token = refreshed ??
        await FirebaseMessaging.instance
            .getToken(vapidKey: kIsWeb && webKey.isNotEmpty ? webKey : null);
    if (token == null || uid != user) {
      throw StateError('Device registration unavailable.');
    }
    final devices = FirebaseFirestore.instance
        .collection('users')
        .doc(user)
        .collection('devices');
    final id = await prefs.getString('pushDevice') ?? devices.doc().id;
    await prefs.setString('pushDevice', id);
    await devices.doc(id).set({
      'token': token,
      'updatedAt': FieldValue.serverTimestamp()
    }).timeout(const Duration(seconds: 15));
    if (uid != user) return;
    await prefs.setString('pushOwner', user);
    enabled.value = true;
  }

  static Future<void> toggle(bool value) async {
    final user = uid;
    if (user == null) return;
    if (value) {
      if (kIsWeb && webKey.isEmpty) {
        throw StateError(
            'Browser alerts need the Firebase web push public key. In-app alerts remain available.');
      }
      final settings = await FirebaseMessaging.instance
          .requestPermission(alert: true, sound: true, badge: true);
      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        throw StateError(
            'Allow notifications in device or browser settings to enable alerts.');
      }
      await register(user);
    } else {
      final id = await prefs.getString('pushDevice');
      if (id != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user)
            .collection('devices')
            .doc(id)
            .delete()
            .timeout(const Duration(seconds: 15));
      }
      await prefs.remove('pushOwner');
      enabled.value = false;
      await FirebaseMessaging.instance.deleteToken();
    }
  }
}

class PushControl extends StatefulWidget {
  const PushControl({super.key});
  @override
  State<PushControl> createState() => _PushControlState();
}

class _PushControlState extends State<PushControl> {
  bool busy = false;
  Future<void> change(bool value) async {
    setState(() => busy = true);
    try {
      await PushService.toggle(value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is StateError
                ? e.message
                : 'Unable to update device alerts. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
      valueListenable: PushService.enabled,
      builder: (context, value, _) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
              kIsWeb ? 'Browser push alerts' : 'Android push alerts'),
          subtitle: Text(busy ? 'Updating…' : 'On this device'),
          value: value,
          onChanged: busy ? null : change));
}

// Hold taps until login, verification and role selection are complete.
class PushSession extends StatefulWidget {
  final String user;
  final Widget child;
  const PushSession({super.key, required this.user, required this.child});
  @override
  State<PushSession> createState() => _PushSessionState();
}

class _PushSessionState extends State<PushSession> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      PushService.readyUser = widget.user;
      PushService.flush();
    });
  }

  @override
  void dispose() {
    PushService.readyUser = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

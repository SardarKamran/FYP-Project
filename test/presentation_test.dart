import 'package:labour_app_android_studio/screens/customer/view_bids_screen.dart';
import 'package:labour_app_android_studio/screens/common/notification_screen.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/screens/auth/login_screen.dart';
import 'package:labour_app_android_studio/screens/auth/register_screen.dart';
import 'package:labour_app_android_studio/screens/common/role_selection_screen.dart';
import 'package:labour_app_android_studio/screens/customer/customer_home_screen.dart';
import 'package:labour_app_android_studio/screens/customer/post_job_screen.dart';
import 'package:labour_app_android_studio/screens/customer/my_jobs_screen.dart';
import 'package:labour_app_android_studio/screens/customer/review_screen.dart';
import 'package:labour_app_android_studio/design.dart';
import 'package:labour_app_android_studio/screens/worker/worker_style.dart';

void main() {
  const capture = bool.fromEnvironment('PREVIEW');
  if (capture) {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() async {
      for (final item in {
        'Roboto': 'C:/Windows/Fonts/segoeui.ttf',
        'MaterialIcons':
            'build/unit_test_assets/fonts/MaterialIcons-Regular.otf'
      }.entries) {
        final file = File(item.value);
        if (await file.exists()) {
          final loader = FontLoader(item.key)
            ..addFont(file
                .readAsBytes()
                .then((bytes) => ByteData.sublistView(bytes)));
          await loader.load();
        }
      }
    });
  }
  testWidgets(
      'Short forms respect the top inset and remain reachable after rotation',
      (tester) async {
    final view = tester.view;
    view.devicePixelRatio = 1;
    view.padding = const FakeViewPadding(top: 28);
    addTearDown(view.resetPadding);
    addTearDown(view.resetViewInsets);
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);
    for (final size in [const Size(360, 820), const Size(640, 320)]) {
      view.physicalSize = size;
      view.viewInsets =
          FakeViewPadding(bottom: size.width > size.height ? 125 : 0);
      await tester.pumpWidget(MaterialApp(
          theme: labourTheme,
          home: MediaQuery(
              data: MediaQueryData.fromView(view)
                  .copyWith(textScaler: TextScaler.linear(1.4)),
              child: FormPage(
                  title: 'Reset password',
                  subtitle: 'Enter your email address',
                  back: true,
                  children: [
                    const TextField(),
                    FilledButton(
                        onPressed: () {}, child: const Text('Send reset link'))
                  ]))));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(Wordmark)).dy,
          inInclusiveRange(28, 48));
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
  for (final width in [320, 360, 412, 900]) {
    testWidgets('Account, services and marketplace layout at $width',
        (tester) async {
      tester.view.physicalSize = Size(width.toDouble(), 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final input = TextEditingController();
      final key = GlobalKey();
      final scenes = <String, Widget>{
        'worker': const WorkerSurface(
            title: 'Worker profile',
            child: SingleChildScrollView(
                padding: EdgeInsets.all(22),
                child: WorkerBio({
                  'name': 'Kamran Ali',
                  'experience': '6 years',
                  'location': 'Abbottabad',
                  'skills': ['Electrician', 'AC Technician'],
                  'about': 'I install and repair wiring and lighting.'
                }, stats: WorkerStats(completed: 24, reviews: 18)))),
        'alerts': WorkerSurface(
            title: 'Notifications',
            child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                children: [
                  AlertRow(data: const {
                    'type': 'bid',
                    'title': 'New bid received',
                    'message': 'Kamran placed a bid on your job.'
                  }, onOpen: () {}, onMarkRead: () {}),
                  const Divider(),
                  AlertRow(data: const {
                    'type': 'completed',
                    'title': 'Job completed',
                    'message': 'The customer marked Electrician as completed.'
                  }, onOpen: () {}, onMarkRead: () {})
                ])),
        'offer': WorkerSurface(
            title: 'Compare offers',
            child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  const Text('Electrician', style: heading),
                  OfferRow(
                      status: 'pending',
                      bid: const {
                        'amount': '1500',
                        'workerName': 'Kamran Ali',
                        'message': 'Available tomorrow morning.'
                      },
                      onProfile: () {},
                      onAccept: () {},
                      onReject: () {})
                ])),
        'login': const LoginScreen(),
        'register': const RegisterScreen(),
        'roles': const RoleSelectionScreen(),
        'directory': Scaffold(
            body: WorkerWidth(
                child: ServiceDirectory(
                    controller: input,
                    items: const [
                      {'name': 'Plumber', 'icon': Icons.plumbing},
                      {
                        'name': 'Electrician',
                        'icon': Icons.electrical_services
                      },
                      {'name': 'Painter', 'icon': Icons.format_paint},
                      {'name': 'Cleaner', 'icon': Icons.cleaning_services},
                      {'name': 'Carpenter', 'icon': Icons.handyman},
                      {'name': 'Driver', 'icon': Icons.drive_eta}
                    ],
                    post: () {},
                    select: (_) {}))),
        'post': const PostJobScreen(),
        'review': ReviewForm(
            worker: 'Kamran Ali',
            service: 'Electrician',
            submit: (_, __) async {}),
        'jobs': Scaffold(
            body: WorkerWidth(
                child: ListView(padding: const EdgeInsets.all(22), children: [
          const JobsTitle(),
          JobRow(
              job: const {
                'service': 'Electrician',
                'status': 'completed',
                'location': 'Abbottabad',
                'workerName': 'Kamran',
                'acceptedAmount': '1500'
              },
              onBids: () {},
              review: TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.star_outline),
                  label: const Text('Rate this service'))),
          const Divider(),
          JobRow(job: const {
            'service': 'Painter',
            'status': 'open',
            'location': 'Abbottabad',
            'budget': '5000'
          }, onBids: () {}, onCancel: () {}),
        ]))),
      };
      for (final entry in scenes.entries) {
        await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: labourTheme,
                home: entry.value)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: entry.key);
        final title = const {
          'jobs': 'My jobs',
          'alerts': 'Notifications',
          'worker': 'Worker profile',
        }[entry.key];
        if (title != null) {
          expect(tester.getCenter(find.text(title)).dx, closeTo(width / 2, 1));
        }
        if (entry.key == 'alerts') {
          expect(find.byTooltip('Mark read'), findsNWidgets(2));
          expect(find.byTooltip('Mark unread'), findsNothing);
        }
        if (entry.value is LoginScreen || entry.value is RegisterScreen) {
          final art = find.byWidgetPredicate(
              (widget) => widget is CustomPaint && widget.painter is Skyline);
          final title = find
              .text(entry.value is LoginScreen
                  ? 'Welcome back'
                  : 'Create account')
              .first;
          expect(tester.getCenter(find.byType(Wordmark)).dx,
              closeTo(width / 2, 1));
          expect(tester.getBottomLeft(find.byType(Wordmark)).dy,
              lessThan(tester.getTopLeft(art).dy));
          expect(tester.getBottomLeft(art).dy,
              lessThan(tester.getTopLeft(title).dy));
          expect(tester.getTopLeft(find.byType(Wordmark)).dy,
              lessThanOrEqualTo(18));
        }
        if (entry.key == 'roles') {
          final logo = tester.getRect(find.byType(Wordmark));
          expect(logo.center.dx, closeTo(width / 2, 1));
          expect(logo.top, lessThanOrEqualTo(12));
          expect(find.text('Customer'), findsOneWidget);
          expect(find.text('Worker'), findsOneWidget);
        }
        if (capture) {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final shot = await boundary.toImage(pixelRatio: 1);
            final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
            await File('build/${entry.key}-$width.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            shot.dispose();
          });
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      input.dispose();
    });
  }
}

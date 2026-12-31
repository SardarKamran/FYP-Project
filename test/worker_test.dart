import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/worker_policy.dart';
import 'package:labour_app_android_studio/screens/worker/edit_worker_profile_screen.dart';
import 'package:labour_app_android_studio/screens/worker/worker_style.dart';

void main() {
  test('worker creation refreshes stale permission once', () async {
    final calls = <String>[];
    await saveWorkerWithRetry(() async {
      calls.add('save');
      if (calls.length == 1) {
        throw FirebaseException(
            plugin: 'cloud_firestore', code: 'permission-denied');
      }
    }, () async {
      calls.add('refresh');
    });
    expect(calls, ['save', 'refresh', 'save']);
  });
  test('persistent denial stops after one retry', () async {
    var attempts = 0;
    await expectLater(
        saveWorkerWithRetry(() async {
          attempts++;
          throw FirebaseException(
              plugin: 'cloud_firestore', code: 'permission-denied');
        }, () async {}),
        throwsA(isA<FirebaseException>()));
    expect(attempts, 2);
  });
  testWidgets(
      'Profile totals wrap on narrow screens and distinguish zero from missing counts',
      (tester) async {
    for (final n in [null, 0, 1, 24]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SizedBox(
                  width: 175, child: WorkerStats(completed: n, reviews: 1)))));
      expect(find.text("${n ?? '—'} ${n == 1 ? 'Job' : 'Jobs'} completed"),
          findsOneWidget);
      expect(find.text('1 Review'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test('Search excludes offline, incomplete and own profiles', () {
    expect(visibleWorker('w', 'c', {}), isTrue);
    expect(visibleWorker('w', 'w', {}), isFalse);
    expect(visibleWorker('w', 'c', {'workerProfileCompleted': false}), isFalse);
    expect(visibleWorker('w', 'c', {'availability': 'Busy'}), isTrue);
    expect(visibleWorker('w', 'c', {'availability': 'Offline'}), isFalse);
  });
  test('Work tabs isolate the worker and lifecycle', () {
    for (final status in ['open', 'assigned', 'completed', 'cancelled']) {
      final data = {'status': status, 'workerId': 'w'};
      expect(matchesWork(data, 'other', true), isFalse);
      expect(matchesWork(data, 'other', false), isFalse);
      expect(matchesWork(data, 'w', false), status == 'assigned');
      expect(matchesWork(data, 'w', true),
          ['completed', 'cancelled'].contains(status));
    }
  });
  test('Validate fields and preserve custom skills', () {
    expect(workerFieldError('age', '0'), isNotNull);
    expect(workerFieldError('experience', '-3'), isNotNull);
    expect(workerFieldError('location', '  '), isNotNull);
    expect(workerFieldError('about', ''), isNull);
    expect(
        skillsOf({
          'skills': ['Painter', 'Painter', 'Welder']
        }),
        ['Painter', 'Welder']);
  });
  final data = {
    'name': 'Ali',
    'age': '25',
    'experience': '3 years',
    'location': 'Lahore',
    'email': 'private@example.com',
    'phone': '03000000000'
  };
  testWidgets(
      'Public profile keeps personal details out of the UI at large text sizes',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: WorkerSurface(
            title: 'Profile',
            child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: SingleChildScrollView(
                    child: SizedBox(width: 300, child: WorkerBio(data)))))));
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('private@example.com'), findsNothing);
    expect(find.text('03000000000'), findsNothing);
    expect(find.byType(Card), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Profile requires skills and saves multiple services with availability',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 690));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    List<String>? saved;
    String? status;
    await tester.pumpWidget(MaterialApp(
        home: WorkerSurface(
            title: 'Profile',
            child: WorkerForm(
                data: data,
                register: true,
                onSave: (fields, skills, value, point) async {
                  saved = skills;
                  status = value;
                }))));
    Future<void> tap(String label) async {
      final target = find.text(label, findRichText: true);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Create worker profile');
    expect(find.text('Select at least one skill.'), findsOneWidget);
    expect(saved, isNull);
    await tap('Plumber');
    await tap('Mechanic');
    final busy =
        find.byWidgetPredicate((w) => w is WorkerStatus && w.value == 'Busy');
    await tester.ensureVisible(busy);
    await tester.pumpAndSettle();
    await tester.tap(busy);
    await tester.pumpAndSettle();
    await tap('Create worker profile');
    expect(saved, ['Plumber', 'Mechanic']);
    expect(status, 'Busy');
    expect(tester.takeException(), isNull);
  });
}

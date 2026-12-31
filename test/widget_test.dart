import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/customer_policy.dart';
import 'package:labour_app_android_studio/screens/customer/profile_screen.dart';

void main() {
  test('Active customer takes precedence over legacy worker role', () {
    expect(
        selectedRole({'activeRole': 'customer', 'role': 'worker'}), 'customer');
    expect(selectedRole({'activeRole': '', 'role': 'worker'}), isNull);
    expect(selectedRole({'role': 'worker'}), 'worker');
    expect(
        selectedRole({'activeRole': 'worker', 'workerProfileCompleted': false}),
        isNull);
    expect(
        selectedRole({'activeRole': 'worker', 'workerProfileCompleted': true}),
        'worker');
    expect(selectedRole({}), isNull);
  });
  test('Only the owner can close active jobs and only assigned jobs can finish',
      () {
    for (final status in [
      'open',
      'assigned',
      'completed',
      'cancelled',
      'bad'
    ]) {
      final job = {'customerId': 'owner', 'status': status};
      expect(canCloseJob('owner', job, 'completed'), status == 'assigned');
      expect(canCloseJob('owner', job, 'cancelled'),
          ['open', 'assigned'].contains(status));
      for (final target in ['completed', 'cancelled']) {
        expect(canCloseJob('other', job, target), isFalse);
      }
      expect(canCloseJob('owner', job, 'open'), isFalse);
      expect(isClosed(status), ['completed', 'cancelled'].contains(status));
    }
  });
  test('Budget is optional but must be a positive price when entered', () {
    for (final value in ['', '1250', ' 15.25 ']) {
      expect(validBudget(value), isTrue);
    }
    for (final value in ['0', '-10', '1.333', 'NaN', 'free']) {
      expect(validBudget(value), isFalse);
    }
  });
  test('Profile validation accepts local and international phone formats', () {
    expect(profileError('Ali', '03001234567'), isNull);
    expect(profileError('Ali', '+92 300-1234567'), isNull);
    expect(profileError('  ', '03001234567'), isNotNull);
    expect(profileError('Ali', '123abc'), isNotNull);
  });
  testWidgets('Customer can correct invalid details and save trimmed changes',
      (tester) async {
    final writes = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CustomerDetails(
                name: 'Ali',
                phone: '03001234567',
                onSave: (name, phone, photo) async {
                  writes.addAll([name, phone]);
                }))));
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Edit profile');
    await tester.enterText(find.byType(TextField).first, '  Sara  ');
    await tester.enterText(find.byType(TextField).last, '123');
    await tap('Save changes');
    expect(writes, isEmpty);
    expect(find.textContaining('7 to 15'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '03001234568');
    await tap('Save changes');
    expect(writes, ['Sara', '03001234568']);
    expect(find.text('Profile saved'), findsOneWidget);
  });
  testWidgets('Cancel restores the original profile without a write',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CustomerDetails(
                name: 'Ali',
                phone: '03001234567',
                onSave: (_, __, ___) async {
                  fail('Unexpected save');
                }))));
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Other');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Ali');
  });
}

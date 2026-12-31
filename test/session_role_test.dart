import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labour_app_android_studio/main.dart';
import 'package:labour_app_android_studio/screens/common/role_selection_screen.dart';

void main() {
  testWidgets('Every login requires a fresh choice, including the same user',
      (tester) async {
    Widget session(String uid) => MaterialApp(
        home: SessionRoleGate(
            key: ValueKey(uid), child: const Text('Saved dashboard')));
    final picker = find.byType(RoleSelectionScreen);
    Future<void> choose() async {
      expect(picker, findsOneWidget);
      expect(find.text('Saved dashboard'), findsNothing);
      tester.widget<RoleSelectionScreen>(picker).onSelected!();
      await tester.pump();
      expect(find.text('Saved dashboard'), findsOneWidget);
    }

    await tester.pumpWidget(session('a'));
    await choose();
    await tester.pumpWidget(session('a'));
    expect(picker, findsNothing);
    await tester.pumpWidget(const MaterialApp(home: Text('Signed out')));
    await tester.pumpWidget(session('a'));
    await choose();
    await tester.pumpWidget(session('b'));
    await choose();
  });
}

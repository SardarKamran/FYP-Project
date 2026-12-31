import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:labour_app_android_studio/screens/common/profile_photo.dart';
import 'package:labour_app_android_studio/screens/customer/profile_screen.dart';
import 'package:labour_app_android_studio/screens/worker/worker_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = img.encodePng(img.Image(width: 900, height: 500));
  test('Large landscape photos become small square JPEGs', () async {
    final result = await profileThumbnail(source,
        chooseCrop: (image) async => Rect.fromLTWH(
            0, 0, image.height.toDouble(), image.height.toDouble()));
    final decoded = img.decodeJpg(base64Decode(result!))!;
    expect(decoded.width, 224);
    expect(decoded.height, 224);
    expect(result.length, lessThan(150000));
  });

  test('Crop uses the selected pixels and discards cancelled selections',
      () async {
    final pixels = img.Image(width: 100, height: 50);
    for (final p in pixels) {
      p.setRgb(p.x < 50 ? 255 : 0, 0, p.x >= 50 ? 255 : 0);
    }
    final bytes = img.encodePng(pixels);
    final result = await profileThumbnail(bytes,
        chooseCrop: (_) async => const Rect.fromLTWH(50, 0, 50, 50));
    final pixel = img.decodeJpg(base64Decode(result!))!.getPixel(112, 112);
    expect(pixel.b, greaterThan(240));
    expect(pixel.r, lessThan(10));
    expect(
        await profileThumbnail(bytes, chooseCrop: (_) async => null), isNull);
  });

  testWidgets('Crop preview supports drag, reset, zoom and close',
      (tester) async {
    final image = (await tester
        .runAsync(() => createTestImage(width: 600, height: 300)))!;
    addTearDown(image.dispose);
    Rect? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.push<Rect>(
                      context,
                      MaterialPageRoute(
                          builder: (_) => PhotoCropScreen(image: image)));
                },
                child: const Text('Choose')))));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Choose');
    await tester.drag(find.byType(ClipOval), const Offset(-100, 0));
    await tester.pump();
    await tap('Use photo');
    expect(result!.center.dx, greaterThan(300));
    await tap('Choose');
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, greaterThan(1));
    await tap('Reset');
    await tap('Use photo');
    expect(result, const Rect.fromLTWH(150, 0, 300, 300));
    await tap('Choose');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('Customer photo removal can be cancelled or saved',
      (tester) async {
    String? saved;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: CustomerDetails(
                    name: 'Ali',
                    phone: '03001234567',
                    photo: base64Encode(source),
                    onSave: (name, phone, photo) async {
                      saved = photo;
                    })))));
    for (final action in ['Cancel', 'Save changes']) {
      await tester.tap(find.text('Edit profile'));
      await tester.pump();
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump();
      expect(find.text('Add photo'), findsOneWidget);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      if (action == 'Cancel') {
        expect(saved, isNull);
        expect(find.byType(Image), findsOneWidget);
      }
    }
    expect(saved, '');
  });
  testWidgets('Worker bio uses only the worker photo', (tester) async {
    for (final key in ['customerPhoto', 'workerPhoto']) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: WorkerBio({'name': 'Ali', key: base64Encode(source)}))));
      expect(find.byType(Image),
          key == 'workerPhoto' ? findsOneWidget : findsNothing);
    }
  });
}

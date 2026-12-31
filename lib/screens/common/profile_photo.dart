import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../design.dart';

// Keep only a small square JPEG in the profile, without original metadata.
Future<String?> profileThumbnail(Uint8List bytes,
    {required Future<Rect?> Function(ui.Image) chooseCrop}) async {
  final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (width, height) {
    if (width <= 768 && height <= 768) return const ui.TargetImageSize();
    return width > height
        ? const ui.TargetImageSize(width: 768)
        : const ui.TargetImageSize(height: 768);
  });
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final crop = await chooseCrop(image);
      if (crop == null) return null;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw const FormatException();
      final pixels = img.Image.fromBytes(
          width: image.width,
          height: image.height,
          bytes: data.buffer,
          bytesOffset: data.offsetInBytes,
          numChannels: 4);
      final side = math.max(1, crop.width.round());
      final region = img.copyCrop(pixels,
          x: crop.left.round().clamp(0, image.width - side),
          y: crop.top.round().clamp(0, image.height - side),
          width: side,
          height: side);
      final square = img.copyResize(region,
          width: 224, height: 224, interpolation: img.Interpolation.linear);
      return base64Encode(img.encodeJpg(square, quality: 82));
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class ProfilePhoto extends StatelessWidget {
  final String name;
  final String? photo;
  const ProfilePhoto({super.key, required this.name, this.photo});

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
        radius: 34,
        backgroundColor: lime,
        foregroundColor: ink,
        child: Text(
            name.trim().isEmpty
                ? '?'
                : name.trim().characters.first.toUpperCase(),
            style: heading));
    final value = photo;
    if (value == null || value.isEmpty || value.length > 150000) {
      return fallback;
    }
    try {
      return ClipOval(
          child: Image.memory(base64Decode(value),
              width: 68,
              height: 68,
              fit: BoxFit.cover,
              semanticLabel: 'Profile photo',
              errorBuilder: (_, error, stack) => fallback));
    } on FormatException {
      return fallback;
    }
  }
}

class ProfilePhotoEditor extends StatelessWidget {
  final String name;
  final String? photo;
  final bool busy;
  final bool saving;
  final ValueChanged<bool> onBusy;
  final ValueChanged<String> onChanged;

  const ProfilePhotoEditor(
      {super.key,
      required this.name,
      required this.photo,
      required this.busy,
      required this.saving,
      required this.onBusy,
      required this.onChanged});

  Future<void> pick(BuildContext context) async {
    onBusy(true);
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 768,
          maxHeight: 768,
          requestFullMetadata: false);
      if (file == null) return;
      if (await file.length() > 12 * 1024 * 1024) throw const FormatException();
      final result = await profileThumbnail(await file.readAsBytes(),
          chooseCrop: (image) async {
        if (!context.mounted) return null;
        final route = MaterialPageRoute<Rect>(
            builder: (_) => PhotoCropScreen(image: image));
        final crop = await Navigator.of(context).push(route);
        // The preview still paints the decoded image during the exit animation.
        await route.completed;
        return crop;
      });
      if (context.mounted && result != null) onChanged(result);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not open photo. Try a JPG or PNG under 12 MB.')));
      }
    } finally {
      if (context.mounted) onBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo?.isNotEmpty ?? false;
    final choose = busy || saving ? null : () => pick(context);
    return Row(children: [
      GestureDetector(
          onTap: choose,
          excludeFromSemantics: true,
          child: ProfilePhoto(name: name, photo: photo)),
      const SizedBox(width: 12),
      Expanded(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        TextButton.icon(
            onPressed: choose,
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_a_photo_outlined),
            label: Text(hasPhoto ? 'Change photo' : 'Add photo')),
        if (hasPhoto)
          IconButton(
              tooltip: 'Remove photo',
              icon: const Icon(Icons.delete_outline),
              onPressed: saving || busy ? null : () => onChanged('')),
      ]))
    ]);
  }
}

class PhotoCropScreen extends StatefulWidget {
  final ui.Image image;
  const PhotoCropScreen({super.key, required this.image});

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  double zoom = 1;
  double startZoom = 1;
  Offset anchor = Offset.zero;
  Size get size =>
      Size(widget.image.width.toDouble(), widget.image.height.toDouble());
  late Offset center = size.center(Offset.zero);
  double get side => size.shortestSide / zoom;
  Rect get crop => Rect.fromCenter(center: center, width: side, height: side);

  // Keep the focal point under the fingers, in source image coordinates.
  void update(double scale, Offset focus, Offset target) {
    setState(() {
      zoom = scale.clamp(1.0, 4.0);
      final next = target - focus * side;
      final half = side / 2;
      center = Offset(next.dx.clamp(half, size.width - half),
          next.dy.clamp(half, size.height - half));
    });
  }

  Widget preview(double width) {
    Offset relative(Offset point) => point / width - const Offset(.5, .5);
    return GestureDetector(
      onScaleStart: (d) {
        startZoom = zoom;
        anchor = center + relative(d.localFocalPoint) * side;
      },
      onScaleUpdate: (d) =>
          update(startZoom * d.scale, relative(d.localFocalPoint), anchor),
      child: ClipOval(
          child: CustomPaint(
              size: Size.square(width),
              painter: _CropPainter(widget.image, crop))),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Crop photo'),
            leading: const CloseButton(),
            actions: [
              TextButton(
                  onPressed: () =>
                      update(1, Offset.zero, size.center(Offset.zero)),
                  child: const Text('Reset'))
            ]),
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                LayoutBuilder(
                    builder: (context, constraints) => preview(math.min(
                        constraints.maxWidth,
                        math.max(
                            160.0, MediaQuery.sizeOf(context).height * .46)))),
                const SizedBox(height: 20),
                const Text(
                    'Drag to reposition. Pinch or use the slider to zoom.',
                    style: caption,
                    textAlign: TextAlign.center),
                Row(children: [
                  const Icon(Icons.zoom_out),
                  Expanded(
                      child: Slider(
                          min: 1,
                          max: 4,
                          value: zoom,
                          semanticFormatterCallback: (v) =>
                              '${(v * 100).round()}%',
                          onChanged: (v) => update(v, Offset.zero, center))),
                  const Icon(Icons.zoom_in),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context, crop),
                        icon: const Icon(Icons.check),
                        label: const Text('Use photo'))),
              ])),
        ))),
      );
}

class _CropPainter extends CustomPainter {
  final ui.Image image;
  final Rect crop;
  const _CropPainter(this.image, this.crop);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(image, crop, Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_CropPainter oldDelegate) =>
      image != oldDelegate.image || crop != oldDelegate.crop;
}

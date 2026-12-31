import 'package:flutter/material.dart';

const ink = Color(0xff101C2B);
const surface = Color(0xff192B3E);
const lime = Color(0xffD0FA72);
const muted = Color(0xffACBECE);
const rule = Color(0xff304154);
const heading = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -.75,
    height: 1.2);
const caption = TextStyle(color: muted, fontSize: 14, height: 1.5);
const display = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.35,
    height: 1.1);
const eyebrow = TextStyle(
    color: lime,
    fontSize: 12,
    letterSpacing: 1.45,
    fontWeight: FontWeight.w700);
const _shape =
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
final labourTheme = ThemeData(
  useMaterial3: true,
  fontFamily: "Roboto",
  brightness: Brightness.dark,
  scaffoldBackgroundColor: ink,
  colorScheme:
      ColorScheme.fromSeed(seedColor: lime, brightness: Brightness.dark)
          .copyWith(
              primary: lime,
              onPrimary: ink,
              secondary: lime,
              onSecondary: ink,
              surface: ink,
              onSurface: const Color(0xffF5F8FC),
              onSurfaceVariant: muted,
              surfaceContainer: surface,
              surfaceContainerHigh: surface,
              outlineVariant: rule,
              error: const Color(0xffffad9f)),
  visualDensity: VisualDensity.standard,
  dividerTheme: const DividerThemeData(color: rule, space: 1, thickness: 1),
  appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      centerTitle: true,
      scrolledUnderElevation: 0,
      titleSpacing: 14,
      toolbarHeight: 56,
      titleTextStyle: TextStyle(
          fontFamily: "Roboto",
          color: Colors.white,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -.55)),
  textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 16, height: 1.4),
      bodyMedium: TextStyle(fontSize: 15, height: 1.4),
      titleMedium: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -.2)),
  filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: ink,
          disabledBackgroundColor: rule,
          disabledForegroundColor: muted,
          minimumSize: const Size(64, 50),
          shape: _shape,
          textStyle: const TextStyle(
              fontFamily: "Roboto", fontSize: 16, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 22))),
  elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: ink,
          shape: _shape,
          minimumSize: const Size(64, 48),
          elevation: 0)),
  outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          shape: _shape,
          side: const BorderSide(color: rule),
          minimumSize: const Size(64, 48))),
  textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          textStyle: const TextStyle(
              fontFamily: "Roboto", fontWeight: FontWeight.w600, fontSize: 15),
          minimumSize: const Size(48, 48))),
  tabBarTheme: const TabBarThemeData(
      labelColor: lime,
      unselectedLabelColor: muted,
      dividerColor: rule,
      indicatorColor: lime),
  bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: surface, showDragHandle: true),
  dialogTheme: const DialogThemeData(backgroundColor: surface),
  snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xffE5F1FB),
      contentTextStyle: TextStyle(color: ink, fontWeight: FontWeight.w600),
      actionTextColor: Color(0xff225347)),
  inputDecorationTheme: const InputDecorationTheme(
      labelStyle: TextStyle(color: muted),
      hintStyle: TextStyle(color: muted),
      prefixIconColor: muted,
      suffixIconColor: muted,
      contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: rule)),
      focusedBorder:
          UnderlineInputBorder(borderSide: BorderSide(color: lime, width: 2))),
);

class Wordmark extends StatelessWidget {
  final bool compact;
  const Wordmark({super.key, this.compact = false});
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Transform.rotate(
            angle: -.68,
            child: const Icon(Icons.link_rounded, color: lime, size: 36)),
        if (!compact) ...[
          const SizedBox(width: 6),
          const Text.rich(
              TextSpan(text: 'Labour', children: [
                TextSpan(text: 'Link', style: TextStyle(color: lime))
              ]),
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  letterSpacing: -.85))
        ]
      ]);
}

// An original skyline drawn in logical coordinates so it stays sharp on web.
class Skyline extends CustomPainter {
  const Skyline();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 320, s.height / 180);
    final p = Paint();
    void line(double x, double y, double u, double v, Color color,
        [double width = 1]) {
      c.drawLine(
          Offset(x, y),
          Offset(u, v),
          p
            ..color = color
            ..strokeWidth = width);
    }

    void rect(double x, double y, double w, double h, Color color) {
      c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = color);
    }

    const back = Color(0xff254259),
        front = Color(0xff172E43),
        edge = Color(0xff507584);
    c.drawCircle(
        const Offset(226, 90),
        84,
        p
          ..shader = const RadialGradient(
                  colors: [Color(0x366ED6C0), Color(0x006ED6C0)])
              .createShader(const Rect.fromLTWH(142, 6, 168, 168)));
    p.shader = null;
    c.drawCircle(const Offset(238, 86), 34, p..color = lime);
    for (int i = 0; i < 14; i++) {
      final x = 30 + i * 22.0;
      final y = 130 - i * 2.1 - (i * 17 % 27);
      rect(x, y, 19, 180 - y, back);
      for (double t = y + 6; t < 169; t += 9) {
        line(x + 4, t, x + 12, t, edge, 1.5);
      }
    }
    for (int i = 0; i < 11; i++) {
      final x = i * 31.0;
      final y = 156 - i * 3.3 - (i * 19 % 28);
      rect(x, y, 30, 180 - y, front);
      for (double t = y + 8; t < 171; t += 9) {
        for (int j = 0; j < 3; j++) {
          rect(x + 6 + j * 7, t, 3, 4,
              (i + j) % 7 == 1 ? const Color(0xff90BDA8) : back);
        }
      }
    }
    const steel = Color(0xff9FC5CE);
    line(149, 144, 149, 24, steel, 2);
    line(158, 144, 158, 24, steel, 2);
    for (int i = 0; i < 10; i++) {
      final y = 44 + i * 10.0;
      line(149, y, 158, y + 10, edge);
      line(158, y, 149, y + 10, edge);
    }
    line(100, 44, 268, 44, steel, 2);
    line(100, 37, 268, 37, steel, 2);
    for (int i = 0; i < 16; i++) {
      final x = 100 + i * 10.5;
      line(x, 37, x + 5, 44, steel);
      line(x + 5, 44, x + 10.5, 37, steel);
    }
    line(104, 37, 153, 12, steel);
    line(153, 12, 245, 37, steel);
    line(153, 12, 153, 37, steel, 2);
    rect(102, 45, 19, 11, edge);
    rect(158, 45, 14, 12, steel);
    rect(161, 47, 9, 6, ink);
    line(213, 44, 213, 80, ink, 1.6);
    line(213, 80, 199, 94, ink);
    line(213, 80, 227, 94, ink);
    rect(192, 94, 44, 6, ink);
    for (final x in [272.0, 286.0]) {
      line(x, 26, x + 4, 29, steel);
      line(x + 4, 29, x + 8, 25, steel);
    }
  }

  @override
  bool shouldRepaint(Skyline oldDelegate) => false;
}

class Scene extends StatelessWidget {
  final Widget child;
  const Scene({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
            child: DecoratedBox(
                decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Color(0xff15293C), ink],
                        stops: [0, .76])),
                child: const SizedBox.expand())),
        const Positioned(
            right: 0,
            bottom: 0,
            width: 235,
            height: 130,
            child: CustomPaint(painter: Skyline())),
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [ink, Color(0xd9101C2B), Color(0x00101C2B)],
                        stops: [0, .4, .86])))),
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
              ink,
              Colors.transparent,
              Colors.transparent,
              ink
            ],
                        stops: [
              0,
              .14,
              .72,
              1
            ])))),
        child
      ]);
}

class FormPage extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  final bool back;
  const FormPage(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.children,
      this.back = false});
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, bounds) {
        final short = bounds.maxHeight < 520 ||
            MediaQuery.viewInsetsOf(context).bottom > 0;
        final narrow = bounds.maxWidth < 360;
        final gutter = narrow ? 16.0 : 22.0;
        return Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                              padding:
                                  EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
                              child: SizedBox(
                                  height: 48,
                                  child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        if (back)
                                          const Align(
                                              alignment: Alignment.centerLeft,
                                              child: BackButton()),
                                        Padding(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: back ? 48 : 0),
                                            child: const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Wordmark())),
                                      ]))),
                          if (!short)
                            SizedBox(
                                height:
                                    (bounds.maxHeight * .085).clamp(54.0, 82.0),
                                child: Center(
                                    child: AspectRatio(
                                        aspectRatio: 16 / 9,
                                        child: const ClipRect(
                                            child: CustomPaint(
                                                painter: Skyline())))))
                          else
                            const SizedBox(height: 8),
                          Padding(
                              padding:
                                  EdgeInsets.fromLTRB(gutter, 6, gutter, 0),
                              child: Text(title,
                                  textAlign: TextAlign.center,
                                  style: display.copyWith(
                                      fontSize: short
                                          ? 26
                                          : narrow
                                              ? 28
                                              : 32))),
                          Padding(
                              padding:
                                  EdgeInsets.fromLTRB(gutter, 10, gutter, 22),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(subtitle,
                                        textAlign: TextAlign.center,
                                        style: caption),
                                    SizedBox(height: short ? 8 : 16),
                                    ...children
                                  ]))
                        ]))));
      })));
}

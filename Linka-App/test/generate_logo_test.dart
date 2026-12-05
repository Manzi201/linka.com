import 'dart:io';
import 'dart:ui';
// We need to import dart:async for Future, but it's part of dart:core.
import 'dart:math';

// Since this is a standalone dart script, we cannot use window or ui.PictureRecorder easily without Flutter engine initialization if we run it purely with `dart run`.
// Actually, `dart:ui` is a Flutter exclusive package. We can't import `dart:ui` in a standard Dart command-line script.
// To run a script containing `dart:ui`, we must run it as a flutter test or using `flutter run lib/generate_logo.dart`.
// We will write it as a small flutter widget test that generates the image.

import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Generate Logo PNGs', (WidgetTester tester) async {
    const size = 1024.0;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);

    // Give it a transparent background for the logo, or white for the launcher icon.
    // We will generate two: one transparent (logo.png), one white (launcher_icon.png)

    void drawLogo(Canvas c, bool isTransparent) {
      if (!isTransparent) {
        c.drawRect(const Rect.fromLTWH(0, 0, size, size),
            Paint()..color = const Color(0xFFFFFFFF));
      }

      const strokeWidth = size * 0.14; // Thicker strokes like the image
      const center = Offset(size / 2, size / 2);
      const radius = (size - strokeWidth) / 2 - (size * 0.05); // slight padding
      final rect = Rect.fromCircle(center: center, radius: radius);

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      const gap = 30 * pi / 180;
      const sweep = 120 * pi / 180 - gap;

      // Pink (top)
      paint.color = const Color(0xFFFF008A);
      double startPink = 240 * pi / 180 + gap / 2;
      c.drawArc(rect, startPink, sweep, false, paint);

      // Orange (bottom right)
      paint.color = const Color(0xFFFF7A00);
      double startOrange = 0 * pi / 180 + gap / 2;
      c.drawArc(rect, startOrange, sweep, false, paint);

      // Blue (bottom left)
      paint.color = const Color(0xFF007AFF);
      double startBlue = 120 * pi / 180 + gap / 2;
      c.drawArc(rect, startBlue, sweep, false, paint);

      // Draw L inside
      const lThickness = strokeWidth * 1.0;
      final lPaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.fill;

      const lHeight = size * 0.45;
      const lWidth = size * 0.32;
      final lLeft = center.dx - lWidth / 2.5;
      final lTop = center.dy - lHeight / 2;

      // vertical
      c.drawRect(Rect.fromLTWH(lLeft, lTop, lThickness, lHeight), lPaint);
      // horizontal
      c.drawRect(
          Rect.fromLTWH(lLeft, lTop + lHeight - lThickness, lWidth, lThickness),
          lPaint);
    }

    // 1. Transparent Logo
    drawLogo(canvas, true);
    final picture1 = recorder.endRecording();
    final img1 = await picture1.toImage(size.toInt(), size.toInt());
    final byteData1 = await img1.toByteData(format: ImageByteFormat.png);
    if (byteData1 != null) {
      File('assets/logo/logo.png')
          .writeAsBytesSync(byteData1.buffer.asUint8List());
    }

    // 2. Opaque Launcher Icon
    final recorder2 = PictureRecorder();
    final canvas2 = Canvas(recorder2);
    drawLogo(canvas2, false);
    final picture2 = recorder2.endRecording();
    final img2 = await picture2.toImage(size.toInt(), size.toInt());
    final byteData2 = await img2.toByteData(format: ImageByteFormat.png);
    if (byteData2 != null) {
      File('assets/logo/launcher_icon.png')
          .writeAsBytesSync(byteData2.buffer.asUint8List());
    }
  });
}

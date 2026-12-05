import 'package:flutter/material.dart';

class LinkaLogo extends StatelessWidget {
  final double size;
  final bool showTagline;
  final bool useImage;
  final bool showOnlyL;
  final double? borderRadius;

  const LinkaLogo({
    super.key,
    this.size = 150,
    this.showTagline = false,
    this.useImage = false,
    this.showOnlyL = true,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    Widget logoBody = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LinkaLogoPainter(),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        logoBody,
        if (showTagline) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTagPart('TRADE', const Color(0xFF007AFF)),
                _buildDot(),
                _buildTagPart('SHARE', const Color(0xFFFF008A)),
                _buildDot(),
                _buildTagPart('CONNECT', const Color(0xFFFF7A00)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTagPart(String text, Color color) {
    return Text(
      text,
      style: TextStyle(
        fontSize: size * 0.09,
        fontWeight: FontWeight.w900,
        color: color,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildDot() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        '•',
        style: TextStyle(
          fontSize: size * 0.1,
          color: Colors.black12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _LinkaLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.14;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2 - (size.width * 0.02);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    const gap = 30 * 3.1415926535897932 / 180;
    const sweep = 120 * 3.1415926535897932 / 180 - gap;

    // Pink (top right/top) -> 0 is right, 270 is top
    paint.color = const Color(0xFFFF008A);
    double startPink = 240 * 3.1415926535897932 / 180 + gap / 2;
    canvas.drawArc(rect, startPink, sweep, false, paint);

    // Orange (bottom right)
    paint.color = const Color(0xFFFF7A00);
    double startOrange = 0 * 3.1415926535897932 / 180 + gap / 2;
    canvas.drawArc(rect, startOrange, sweep, false, paint);

    // Blue (left)
    paint.color = const Color(0xFF007AFF);
    double startBlue = 120 * 3.1415926535897932 / 180 + gap / 2;
    canvas.drawArc(rect, startBlue, sweep, false, paint);

    // Draw the straight "L"
    final lThickness = strokeWidth * 0.95;
    final lPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.fill;

    final lHeight = size.height * 0.45;
    final lWidth = size.width * 0.35;

    // Position the L perfectly centered inside the circle
    final lLeft = center.dx - lWidth / 2.5;
    final lTop = center.dy - lHeight / 2;

    // Vertical line of L
    canvas.drawRect(Rect.fromLTWH(lLeft, lTop, lThickness, lHeight), lPaint);
    // Horizontal line of L
    canvas.drawRect(
        Rect.fromLTWH(lLeft, lTop + lHeight - lThickness, lWidth, lThickness),
        lPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:async';
import 'package:flutter/material.dart';

class TypingLinkaText extends StatefulWidget {
  final TextStyle? style;

  const TypingLinkaText({
    super.key,
    this.style,
  });

  @override
  State<TypingLinkaText> createState() => _TypingLinkaTextState();
}

class _TypingLinkaTextState extends State<TypingLinkaText> {
  String _displayedText = '';
  final List<String> _textCycle = ['Linka', 'Connect', 'Share', 'Trade'];
  int _cycleIndex = 0;
  int _charIndex = 0;
  bool _isDeleting = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTyping();
  }

  void _startTyping() {
    _timer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final currentFullText = _textCycle[_cycleIndex];

      setState(() {
        if (!_isDeleting) {
          _displayedText = currentFullText.substring(0, _charIndex + 1);
          _charIndex++;
          if (_charIndex == currentFullText.length) {
            _isDeleting = true;
            _timer?.cancel();
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) _startTyping();
            });
          }
        } else {
          _displayedText = currentFullText.substring(0, _charIndex - 1);
          _charIndex--;
          if (_charIndex == 0) {
            _isDeleting = false;
            _cycleIndex = (_cycleIndex + 1) % _textCycle.length;
            _timer?.cancel();
            _startTyping();
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = [
      const Color(0xFF0052D4), // Brand Blue for Linka (Link)
      const Color(0xFF0052D4), // Brand Blue for Connect
      const Color(0xFFFF2D55), // Pink for Share (Keep as is unless specified)
      const Color(0xFFFF7A00), // Brand Orange for Trade
    ];

    final currentColor = colors[_cycleIndex];
    final String currentFullText = _textCycle[_cycleIndex];

    final TextStyle baseStyle = (widget.style ??
        const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ));

    Widget textWidget;

    if (currentFullText == 'Linka' && _displayedText.isNotEmpty) {
      // Split Linka into Link (Blue) and a (Orange)
      List<TextSpan> spans = [];
      String linkPart = 'Link';

      if (_displayedText.length <= linkPart.length) {
        spans.add(TextSpan(
            text: _displayedText,
            style: baseStyle.copyWith(color: const Color(0xFF0052D4))));
      } else {
        spans.add(TextSpan(
            text: linkPart,
            style: baseStyle.copyWith(color: const Color(0xFF0052D4))));
        spans.add(TextSpan(
            text: _displayedText.substring(linkPart.length),
            style: baseStyle.copyWith(color: const Color(0xFFFF7A00))));
      }

      textWidget = RichText(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(children: spans),
      );
    } else {
      textWidget = Text(
        _displayedText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle.copyWith(color: currentColor),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          textWidget,
          // Blinking cursor
          _BlinkingCursor(
            height: (widget.style?.fontSize ?? 24) * 0.8,
            color: currentFullText == 'Linka' && _displayedText.length > 4
                ? const Color(0xFFFF7A00)
                : currentColor,
          ),
        ],
      ),
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  final double height;
  final Color color;
  const _BlinkingCursor({required this.height, required this.color});

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 3,
        height: widget.height,
        margin: const EdgeInsets.only(left: 2),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

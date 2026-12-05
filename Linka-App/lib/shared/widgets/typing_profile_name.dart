import 'dart:async';
import 'package:flutter/material.dart';

class TypingProfileName extends StatefulWidget {
  final String name;
  final TextStyle? style;

  const TypingProfileName({
    super.key,
    required this.name,
    this.style,
  });

  @override
  State<TypingProfileName> createState() => _TypingProfileNameState();
}

class _TypingProfileNameState extends State<TypingProfileName> {
  String _displayedText = '';
  int _charIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTyping();
  }

  @override
  void didUpdateWidget(TypingProfileName oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _timer?.cancel();
      _displayedText = '';
      _charIndex = 0;
      _startTyping();
    }
  }

  void _startTyping() {
    _timer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_charIndex < widget.name.length) {
        setState(() {
          _displayedText = widget.name.substring(0, _charIndex + 1);
          _charIndex++;
        });
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final TextStyle baseStyle = (widget.style ??
        TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: theme.colorScheme.onSurface,
        ));

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            _displayedText,
            style: baseStyle,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (_charIndex < widget.name.length)
          _BlinkingCursor(
            height: baseStyle.fontSize! * 0.8,
            color: baseStyle.color ?? theme.colorScheme.primary,
          ),
      ],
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
        width: 2,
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

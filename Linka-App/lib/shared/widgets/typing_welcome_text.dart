import 'dart:async';
import 'package:flutter/material.dart';

class TypingWelcomeText extends StatefulWidget {
  final String text;
  final TextStyle? style;

  const TypingWelcomeText({
    super.key,
    this.text = 'Welcome Back',
    this.style,
  });

  @override
  State<TypingWelcomeText> createState() => _TypingWelcomeTextState();
}

class _TypingWelcomeTextState extends State<TypingWelcomeText> {
  String _displayedText = '';
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTyping();
  }

  @override
  void didUpdateWidget(TypingWelcomeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _timer?.cancel();
      setState(() {
        _displayedText = '';
        _currentIndex = 0;
      });
      _startTyping();
    }
  }

  void _startTyping() {
    _timer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (_currentIndex < widget.text.length) {
        setState(() {
          _displayedText += widget.text[_currentIndex];
          _currentIndex++;
        });
      } else {
        _timer?.cancel();
        // Wait then restart
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _displayedText = '';
              _currentIndex = 0;
            });
            _startTyping();
          }
        });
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
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        colors: [
          Color(0xFF007AFF), // Blue
          Color(0xFFFF008A), // Pink
          Color(0xFFFF7A00), // Orange
        ],
      ).createShader(bounds),
      child: Text(
        _displayedText,
        style: (widget.style ?? const TextStyle()).copyWith(
          color: Colors.white, // Color is overridden by ShaderMask
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

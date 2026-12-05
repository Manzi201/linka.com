import 'package:flutter/material.dart';

class LinkaBackButton extends StatelessWidget {
  final Color? color;
  final VoidCallback? onPressed;

  const LinkaBackButton({super.key, this.color, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      icon: Icon(
        Icons.arrow_back,
        size: 24,
        color: color ?? theme.colorScheme.onSurface,
      ),
      tooltip: 'Back',
      onPressed: onPressed ?? () => Navigator.maybePop(context),
    );
  }
}

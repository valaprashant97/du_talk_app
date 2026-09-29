import 'package:flutter/material.dart';

class CollapsedHeaderButton extends StatelessWidget {
  final VoidCallback onTap;
  final Color iconColor;
  final Color hoverColor;

  const CollapsedHeaderButton({
    super.key,
    required this.onTap,
    required this.iconColor,
    required this.hoverColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: hoverColor,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        child: Image.asset(
          'assets/app_logo/logo.png',
          width: 28,
          height: 28,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

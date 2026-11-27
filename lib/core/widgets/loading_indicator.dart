import 'package:flutter/material.dart';

class AppLoadingIndicator extends StatelessWidget {
  final Color color;
  final double strokeWidth;

  const AppLoadingIndicator({
    super.key,
    this.color = const Color(0xFF2ECC71),
    this.strokeWidth = 4.0,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

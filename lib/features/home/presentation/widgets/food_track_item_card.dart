import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class FoodTrackItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final int index;
  final VoidCallback onTap;

  const FoodTrackItemCard({
    super.key,
    required this.item,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final status = item['status'] as String;

    final statusColor = status == 'Healthy'
        ? const Color(0xFF2ECC71)
        : status == 'Avoid'
            ? const Color(0xFFE74C3C)
            : const Color(0xFFE67E22);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 350 + (index * 80).clamp(0, 300)),
      curve: Curves.easeOutQuad,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 15 * (1.0 - value)),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey[100]!, width: 1),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                status == 'Healthy'
                    ? Icons.spa_rounded
                    : status == 'Avoid'
                        ? Icons.fastfood_rounded
                        : Icons.cookie_rounded,
                color: statusColor,
                size: 24,
              ),
            ),
            title: Text(
              item['name'],
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E272C),
              ),
            ),
            subtitle: Text(
              '${item['calories']} kcal | ${status.toUpperCase()}',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.grey,
            ),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

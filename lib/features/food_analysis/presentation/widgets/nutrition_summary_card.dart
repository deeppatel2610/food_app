import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class NutritionSummaryCard extends StatelessWidget {
  final String name;
  final int calories;
  final String status;
  final Color statusColor;

  const NutritionSummaryCard({
    super.key,
    required this.name,
    required this.calories,
    required this.status,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24.0),
        side: BorderSide(color: Colors.grey[100]!, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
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
                  size: 36,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              name,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1E272C),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$calories kcal',
              style: GoogleFonts.outfit(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF27AE60),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$status Selection',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OpenFoodWarningCard extends StatelessWidget {
  const OpenFoodWarningCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: const Color(0xFFFEF9E7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFF39C12), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFD35400),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Open / Unpackaged Food Warning',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: const Color(0xFF7E5109),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'This is loose/unpackaged food, so the exact ingredients cannot be fully determined. The nutritional values and ingredients shown are approximate estimates.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFF9A7D0A),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

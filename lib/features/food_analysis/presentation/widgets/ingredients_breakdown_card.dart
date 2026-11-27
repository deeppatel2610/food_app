import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class IngredientsBreakdownCard extends StatelessWidget {
  final List<dynamic> goodIngredients;
  final List<dynamic> badIngredients;

  const IngredientsBreakdownCard({
    super.key,
    required this.goodIngredients,
    required this.badIngredients,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.list_alt_rounded,
                    color: Color(0xFF27AE60), size: 20),
                const SizedBox(width: 8),
                Text(
                  'Ingredient Breakdown',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E272C),
                  ),
                ),
              ],
            ),
            const Divider(height: 24, thickness: 1.2),
            if (goodIngredients.isNotEmpty) ...[
              Text(
                'Beneficial Ingredients (Good):',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF27AE60),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: goodIngredients.map((ing) {
                  return Chip(
                    avatar: const Icon(Icons.check_circle,
                        color: Color(0xFF2ECC71), size: 16),
                    label: Text(
                      ing.toString(),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFF27AE60),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: const Color(0xFFD4F1E1).withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                          color: Color(0xFFD4F1E1), width: 1.5),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
            ],
            if (badIngredients.isNotEmpty) ...[
              Text(
                'Ingredients to Limit (Avoid):',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFE74C3C),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: badIngredients.map((ing) {
                  return Chip(
                    avatar: const Icon(Icons.cancel,
                        color: Color(0xFFE74C3C), size: 16),
                    label: Text(
                      ing.toString(),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFFC0392B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: const Color(0xFFFADBD8).withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                          color: Color(0xFFFADBD8), width: 1.5),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HealthAdvisoryCard extends StatelessWidget {
  final String advice;

  const HealthAdvisoryCard({super.key, required this.advice});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey[100]!, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    color: Color(0xFFE67E22), size: 22),
                const SizedBox(width: 8),
                Text(
                  'Health Advisory',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E272C),
                  ),
                ),
              ],
            ),
            const Divider(height: 24, thickness: 1.2),
            Text(
              advice,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

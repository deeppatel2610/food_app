import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/utils/formatters.dart';

class ScanHistoryCard extends StatelessWidget {
  final Map<String, dynamic> item;

  const ScanHistoryCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final String foodName = item['name'] ?? 'Scanned Meal';
    final int calories = item['calories'] is num
        ? (item['calories'] as num).toInt()
        : int.tryParse(item['calories']?.toString() ?? '') ?? 0;
    final String rating = item['status'] ?? 'Healthy';
    final String scannedAt = item['scanned_at'] ?? '';
    final bool isEat = item['isEat'] ?? item['is_eat'] ?? false;

    final ratingColor = rating == 'Healthy'
        ? const Color(0xFF2ECC71)
        : rating == 'Avoid'
            ? const Color(0xFFE74C3C)
            : const Color(0xFFE67E22);

    final String dateDisplay = AppFormatters.formatDateTime(
      scannedAt,
      fallback: 'Unknown time',
      separator: ' at ',
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: InkWell(
        onTap: () {
          final Map<String, dynamic> argMap = Map<String, dynamic>.from(item);
          argMap['isFromHistory'] = true;
          Navigator.pushNamed(
            context,
            RouteNames.foodAnalysis,
            arguments: argMap,
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey[100]!, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: ratingColor.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isEat
                      ? Icons.done_all_rounded
                      : Icons.history_toggle_off_rounded,
                  color: isEat ? const Color(0xFF27AE60) : Colors.grey[400],
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      foodName,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: const Color(0xFF1E272C),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dateDisplay,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$calories kcal',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isEat
                          ? const Color(0xFFD4F1E1)
                          : const Color(0xFFECECEC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isEat ? 'Eaten' : 'Scanned',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isEat
                            ? const Color(0xFF27AE60)
                            : Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ActiveWorkoutStats extends StatelessWidget {
  final double calories;
  final double distanceKm;
  final double currentSpeedMps;
  final String category;

  const ActiveWorkoutStats({
    super.key,
    required this.calories,
    required this.distanceKm,
    required this.currentSpeedMps,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    final double speedKmh = currentSpeedMps * 3.6;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E272C),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.orangeAccent,
                  value: calories.toStringAsFixed(0),
                  unit: 'KCAL',
                  label: 'Calories',
                ),
              ),
              Container(width: 1, height: 45, color: Colors.grey[800]),
              Expanded(
                child: _StatTile(
                  icon: Icons.directions_run_rounded,
                  iconColor: Colors.blueAccent,
                  value: distanceKm.toStringAsFixed(2),
                  unit: 'KM',
                  label: 'Distance',
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey[800], height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.speed_rounded,
                  iconColor: const Color(0xFF2ECC71),
                  value: speedKmh.toStringAsFixed(1),
                  unit: 'KM/H',
                  label: 'Live Speed',
                ),
              ),
              Container(width: 1, height: 45, color: Colors.grey[800]),
              Expanded(
                child: _StatTile(
                  icon: Icons.category_rounded,
                  iconColor: Colors.purpleAccent,
                  value: category.isEmpty ? 'General' : category,
                  unit: '',
                  label: 'Category',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String unit;
  final String label;

  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.unit,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.grey[400],
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: GoogleFonts.poppins(
                    color: Colors.grey[500],
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

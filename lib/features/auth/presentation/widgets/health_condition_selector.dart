import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BloodGroupChipSelector extends StatelessWidget {
  final List<String> bloodGroups;
  final String? selectedBloodGroup;
  final void Function(String bg, bool selected) onSelected;

  const BloodGroupChipSelector({
    super.key,
    required this.bloodGroups,
    required this.selectedBloodGroup,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: bloodGroups.map((bg) {
        final isSelected = selectedBloodGroup == bg;
        return ChoiceChip(
          label: Text(
            bg,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
          selected: isSelected,
          selectedColor: const Color(0xFF2ECC71),
          backgroundColor: const Color(0xFFF9FBF9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color:
                  isSelected ? const Color(0xFF2ECC71) : Colors.grey[200]!,
              width: 1.5,
            ),
          ),
          showCheckmark: false,
          elevation: isSelected ? 2 : 0,
          onSelected: (selected) => onSelected(bg, selected),
        );
      }).toList(),
    );
  }
}

class HealthConditionsChipSelector extends StatelessWidget {
  final List<String> conditions;
  final Set<String> selectedConditions;
  final void Function(String condition, bool selected) onSelected;

  const HealthConditionsChipSelector({
    super.key,
    required this.conditions,
    required this.selectedConditions,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: conditions.map((condition) {
        final isSelected = selectedConditions.contains(condition);
        return FilterChip(
          label: Text(
            condition,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.grey[700],
            ),
          ),
          selected: isSelected,
          selectedColor: const Color(0xFFE67E22),
          backgroundColor: const Color(0xFFF9FBF9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color:
                  isSelected ? const Color(0xFFE67E22) : Colors.grey[200]!,
              width: 1.5,
            ),
          ),
          showCheckmark: false,
          onSelected: (selected) => onSelected(condition, selected),
        );
      }).toList(),
    );
  }
}

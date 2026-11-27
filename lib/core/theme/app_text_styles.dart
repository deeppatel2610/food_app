import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextStyle headingLarge({Color color = AppColors.textPrimary}) =>
      GoogleFonts.outfit(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: color,
      );

  static TextStyle headingMedium({Color color = AppColors.textPrimary}) =>
      GoogleFonts.outfit(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: color,
      );

  static TextStyle bodyRegular({Color color = AppColors.textSecondary}) =>
      GoogleFonts.poppins(
        fontSize: 14,
        color: color,
      );
}

class AppDecorations {
  static BoxDecoration glassCard({
    double borderRadius = 20.0,
    Color? borderColor,
    Color? color,
    List<BoxShadow>? shadows,
    BuildContext? context,
  }) {
    final isDark =
        context != null && Theme.of(context).brightness == Brightness.dark;
    final cardColor =
        color ?? (isDark ? AppColors.darkCardBackground : Colors.white);
    final borderCol =
        borderColor ?? (isDark ? AppColors.darkBorder : AppColors.border);

    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderCol.withOpacity(0.6), width: 1.2),
      boxShadow: shadows ??
          [
            BoxShadow(
              color: isDark
                  ? Colors.black.withOpacity(0.25)
                  : const Color(0xFF0F172A).withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
    );
  }

  static BoxDecoration heroCard({
    double borderRadius = 24.0,
    LinearGradient gradient = AppGradients.primaryGradient,
  }) {
    return BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withOpacity(0.3),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  static InputDecoration inputDecoration({
    required String hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    BuildContext? context,
  }) {
    final isDark =
        context != null && Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark ? AppColors.darkSurface : Colors.white;
    final borderCol = isDark ? AppColors.darkBorder : AppColors.border;
    final hintCol = isDark ? AppColors.darkTextMuted : AppColors.textMuted;

    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.poppins(
        color: hintCol,
        fontSize: 14,
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: borderCol.withOpacity(0.8), width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 2.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error, width: 2.0),
      ),
    );
  }
}

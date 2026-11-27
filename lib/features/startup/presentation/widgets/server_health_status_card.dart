import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/loading_indicator.dart';

class ServerHealthStatusCard extends StatelessWidget {
  final bool isChecking;
  final String title;
  final String message;
  final int attempt;
  final int elapsedSeconds;
  final VoidCallback onRetry;

  const ServerHealthStatusCard({
    super.key,
    required this.isChecking,
    required this.title,
    required this.message,
    required this.attempt,
    required this.elapsedSeconds,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final bool showProgressMeta =
        isChecking && (attempt > 1 || elapsedSeconds >= 3);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: AppDecorations.glassCard(
        borderRadius: 24,
        context: context,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isChecking) ...[
            const SizedBox(
              width: 44,
              height: 44,
              child: AppLoadingIndicator(
                color: AppColors.primary,
                strokeWidth: 3.5,
              ),
            ),
          ] else ...[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.error,
                size: 30,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.headingMedium(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          if (showProgressMeta) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withOpacity(0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                attempt > 1
                    ? 'Attempt $attempt • ${elapsedSeconds}s elapsed'
                    : 'Waiting for server • ${elapsedSeconds}s',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
          if (!isChecking) ...[
            const SizedBox(height: 24),
            CustomButton(
              label: AppStrings.retryButtonLabel,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/utils/extensions.dart';

class HomeCalorieBmiCards extends StatelessWidget {
  final AnimationController dashboardAnimationController;
  final Animation<double> calorieProgressAnimation;
  final Animation<double> calorieCountAnimation;
  final double caloriePercent;
  final double consumedCalories;
  final double dailyCalorieTarget;
  final double bmi;
  final String bmiCategory;
  final VoidCallback onBmiTap;

  const HomeCalorieBmiCards({
    super.key,
    required this.dashboardAnimationController,
    required this.calorieProgressAnimation,
    required this.calorieCountAnimation,
    required this.caloriePercent,
    required this.consumedCalories,
    required this.dailyCalorieTarget,
    required this.bmi,
    required this.bmiCategory,
    required this.onBmiTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        children: [
          Expanded(
            child: Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: Colors.grey[150].colorWithBorderDefault(),
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text(
                      'Daily Calories',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AnimatedBuilder(
                      animation: dashboardAnimationController,
                      builder: (context, child) {
                        final currentPercent =
                            caloriePercent * calorieProgressAnimation.value;
                        final animatedCalories =
                            (consumedCalories * calorieCountAnimation.value)
                                .toInt();
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 80,
                              height: 80,
                              child: CircularProgressIndicator(
                                value: currentPercent,
                                strokeWidth: 7,
                                backgroundColor: Colors.grey[100],
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF2ECC71)),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  animatedCalories.toString(),
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1E272C),
                                  ),
                                ),
                                Text(
                                  '/${dailyCalorieTarget.toInt()}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: Colors.grey[500],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Budget Target',
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: Colors.grey[400]),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: InkWell(
              onTap: onBmiTap,
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: Colors.grey[150].colorWithBorderDefault(),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Text(
                        'BMI Status',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF2ECC71).withOpacity(0.08),
                        ),
                        child: Center(
                          child: Text(
                            bmi.toStringAsFixed(1),
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF27AE60),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        bmiCategory,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E272C),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 10,
                            color: Color(0xFF27AE60),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'AI Health Report',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: const Color(0xFF27AE60),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

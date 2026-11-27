import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/features/profile/data/models/ai_bmi_report.dart';

void main() {
  group('AiBmiReport Model Tests', () {
    test('Correctly parses full Gemini AI report JSON payload', () {
      final json = {
        'bmi': 23.4,
        'bmi_category': 'Normal Weight',
        'ideal_weight_range': {
          'min_kg': 58.5,
          'max_kg': 72.0,
        },
        'health_status_summary':
            'You are in optimal physical health with balanced body composition.',
        'risk_assessment': [
          'Low risk of cardiovascular ailments',
          'Slightly low hydration tendency',
        ],
        'personalized_diet_plan': {
          'daily_calories': 2150,
          'macronutrient_split': {
            'protein_percentage': 25,
            'carbs_percentage': 50,
            'fat_percentage': 25,
          },
          'key_foods_to_include': ['Oats', 'Eggs', 'Spinach', 'Greek Yogurt'],
          'foods_to_limit': ['Refined Sugars', 'Deep Fried Snacks'],
        },
        'workout_recommendations': {
          'weekly_goal_summary':
              '150 minutes of moderate aerobic activity + 2 strength sessions',
          'suggested_exercises': [
            'Brisk walking',
            'Bodyweight squats',
            'Swimming'
          ],
          'safety_precautions': 'Warm up 5-10 minutes and stay hydrated',
        },
        'lifestyle_and_hydration_tips': [
          'Drink at least 2.5L of water daily',
          'Target 7-8 hours of sleep nightly',
        ],
        'motivational_verdict':
            'Consistency is key. Keep fueling your body right!',
        'model_used': 'gemini-1.5-flash',
      };

      final report = AiBmiReport.fromJson(json);

      expect(report.bmi, 23.4);
      expect(report.bmiCategory, 'Normal Weight');
      expect(report.minIdealWeight, 58.5);
      expect(report.maxIdealWeight, 72.0);
      expect(report.healthStatusSummary, contains('optimal physical health'));
      expect(report.riskAssessment.length, 2);
      expect(report.dailyCalories, 2150);
      expect(report.macronutrientSplit['Protein'], 25);
      expect(report.macronutrientSplit['Carbs'], 50);
      expect(report.macronutrientSplit['Fat'], 25);
      expect(report.foodsToInclude.length, 4);
      expect(report.foodsToLimit.length, 2);
      expect(report.weeklyWorkoutGoal, contains('150 minutes'));
      expect(report.suggestedExercises.length, 3);
      expect(report.safetyPrecautions, contains('Warm up'));
      expect(report.lifestyleTips.length, 2);
      expect(report.motivationalVerdict, contains('Consistency is key'));
      expect(report.modelUsed, 'gemini-1.5-flash');

      final encoded = report.toJson();
      expect(encoded['bmi'], 23.4);
      expect(encoded['bmi_category'], 'Normal Weight');
      expect(encoded['model_used'], 'gemini-1.5-flash');
    });

    test('Handles missing / null fields gracefully with fallbacks', () {
      final json = <String, dynamic>{};
      final report = AiBmiReport.fromJson(json);

      expect(report.bmi, 0.0);
      expect(report.bmiCategory, 'Normal');
      expect(report.minIdealWeight, 0.0);
      expect(report.maxIdealWeight, 0.0);
      expect(report.riskAssessment, isEmpty);
      expect(report.dailyCalories, 2000);
      expect(report.macronutrientSplit['Protein'], 25);
      expect(report.suggestedExercises, isEmpty);
      expect(report.lifestyleTips, isEmpty);
      expect(report.motivationalVerdict, isEmpty);
      expect(report.modelUsed, 'Gemini AI');
    });
  });
}

class AiBmiReport {
  final double bmi;
  final String bmiCategory;
  final double minIdealWeight;
  final double maxIdealWeight;
  final String healthStatusSummary;
  final List<String> riskAssessment;
  final int dailyCalories;
  final Map<String, int> macronutrientSplit;
  final List<String> foodsToInclude;
  final List<String> foodsToLimit;
  final String weeklyWorkoutGoal;
  final List<String> suggestedExercises;
  final String safetyPrecautions;
  final List<String> lifestyleTips;
  final String motivationalVerdict;
  final String modelUsed;

  AiBmiReport({
    required this.bmi,
    required this.bmiCategory,
    required this.minIdealWeight,
    required this.maxIdealWeight,
    required this.healthStatusSummary,
    required this.riskAssessment,
    required this.dailyCalories,
    required this.macronutrientSplit,
    required this.foodsToInclude,
    required this.foodsToLimit,
    required this.weeklyWorkoutGoal,
    required this.suggestedExercises,
    required this.safetyPrecautions,
    required this.lifestyleTips,
    required this.motivationalVerdict,
    this.modelUsed = 'Gemini AI',
  });

  factory AiBmiReport.fromJson(Map<String, dynamic> json) {
    final diet = json['personalized_diet_plan'] as Map<String, dynamic>? ??
        json['personalizedDietPlan'] as Map<String, dynamic>? ??
        {};
    final macros = diet['macronutrient_split'] as Map<String, dynamic>? ??
        diet['macronutrientSplit'] as Map<String, dynamic>? ??
        {};
    final workout = json['workout_recommendations'] as Map<String, dynamic>? ??
        json['workoutRecommendations'] as Map<String, dynamic>? ??
        {};
    final idealWeight = json['ideal_weight_range'] as Map<String, dynamic>? ??
        json['idealWeightRange'] as Map<String, dynamic>? ??
        {};

    List<String> parseStringList(dynamic list) {
      if (list is List) {
        return list
            .map((item) => item?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return [];
    }

    return AiBmiReport(
      bmi: (json['bmi'] as num?)?.toDouble() ?? 0.0,
      bmiCategory: json['bmi_category']?.toString() ??
          json['bmiCategory']?.toString() ??
          'Normal',
      minIdealWeight: (idealWeight['min_kg'] as num?)?.toDouble() ??
          (idealWeight['minKg'] as num?)?.toDouble() ??
          0.0,
      maxIdealWeight: (idealWeight['max_kg'] as num?)?.toDouble() ??
          (idealWeight['maxKg'] as num?)?.toDouble() ??
          0.0,
      healthStatusSummary: json['health_status_summary']?.toString() ??
          json['healthStatusSummary']?.toString() ??
          '',
      riskAssessment:
          parseStringList(json['risk_assessment'] ?? json['riskAssessment']),
      dailyCalories: (diet['daily_calories'] as num?)?.toInt() ??
          (diet['dailyCalories'] as num?)?.toInt() ??
          2000,
      macronutrientSplit: {
        'Protein': (macros['protein_percentage'] as num?)?.toInt() ??
            (macros['proteinPercentage'] as num?)?.toInt() ??
            (macros['Protein'] as num?)?.toInt() ??
            25,
        'Carbs': (macros['carbs_percentage'] as num?)?.toInt() ??
            (macros['carbsPercentage'] as num?)?.toInt() ??
            (macros['Carbs'] as num?)?.toInt() ??
            50,
        'Fat': (macros['fat_percentage'] as num?)?.toInt() ??
            (macros['fatPercentage'] as num?)?.toInt() ??
            (macros['Fat'] as num?)?.toInt() ??
            25,
      },
      foodsToInclude: parseStringList(diet['key_foods_to_include'] ??
          diet['keyFoodsToInclude'] ??
          diet['foods_to_include']),
      foodsToLimit: parseStringList(diet['foods_to_limit'] ??
          diet['foodsToLimit'] ??
          diet['key_foods_to_limit']),
      weeklyWorkoutGoal: workout['weekly_goal_summary']?.toString() ??
          workout['weeklyGoalSummary']?.toString() ??
          '',
      suggestedExercises: parseStringList(
          workout['suggested_exercises'] ?? workout['suggestedExercises']),
      safetyPrecautions: workout['safety_precautions']?.toString() ??
          workout['safetyPrecautions']?.toString() ??
          '',
      lifestyleTips: parseStringList(json['lifestyle_and_hydration_tips'] ??
          json['lifestyleAndHydrationTips'] ??
          json['lifestyle_tips']),
      motivationalVerdict: json['motivational_verdict']?.toString() ??
          json['motivationalVerdict']?.toString() ??
          '',
      modelUsed: json['model_used']?.toString() ??
          json['modelUsed']?.toString() ??
          'Gemini AI',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'bmi': bmi,
      'bmi_category': bmiCategory,
      'ideal_weight_range': {
        'min_kg': minIdealWeight,
        'max_kg': maxIdealWeight,
      },
      'health_status_summary': healthStatusSummary,
      'risk_assessment': riskAssessment,
      'personalized_diet_plan': {
        'daily_calories': dailyCalories,
        'macronutrient_split': {
          'protein_percentage': macronutrientSplit['Protein'] ?? 25,
          'carbs_percentage': macronutrientSplit['Carbs'] ?? 50,
          'fat_percentage': macronutrientSplit['Fat'] ?? 25,
        },
        'key_foods_to_include': foodsToInclude,
        'foods_to_limit': foodsToLimit,
      },
      'workout_recommendations': {
        'weekly_goal_summary': weeklyWorkoutGoal,
        'suggested_exercises': suggestedExercises,
        'safety_precautions': safetyPrecautions,
      },
      'lifestyle_and_hydration_tips': lifestyleTips,
      'motivational_verdict': motivationalVerdict,
      'model_used': modelUsed,
    };
  }
}

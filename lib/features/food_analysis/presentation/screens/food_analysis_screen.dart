import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/dialog_helper.dart';
import '../../data/repositories/food_repository.dart';
import '../widgets/ingredients_breakdown_card.dart';
import '../widgets/nutrition_summary_card.dart';

class FoodAnalysisScreen extends StatefulWidget {
  const FoodAnalysisScreen({super.key});

  @override
  State<FoodAnalysisScreen> createState() => _FoodAnalysisScreenState();
}

class _FoodAnalysisScreenState extends State<FoodAnalysisScreen> {
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final foodData =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    final bool isFromHistory = foodData['isFromHistory'] ?? false;

    final String name = foodData['name'] ?? 'Scanned Meal';
    final int calories = foodData['calories'] is num
        ? (foodData['calories'] as num).toInt()
        : int.tryParse(foodData['calories']?.toString() ?? '') ?? 0;
    final String status = foodData['status'] ?? 'Healthy';
    final String advice = foodData['advice'] ?? '';
    final bool isOpenFood = foodData['isOpenFood'] ?? false;

    final List<dynamic> goodIngredients = foodData['goodIngredients'] ?? [];
    final List<dynamic> badIngredients = foodData['badIngredients'] ?? [];

    final statusColor = status == 'Healthy'
        ? const Color(0xFF2ECC71)
        : status == 'Avoid'
            ? const Color(0xFFE74C3C)
            : const Color(0xFFE67E22);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Nutrition Analysis',
          style: GoogleFonts.outfit(
              fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NutritionSummaryCard(
                    name: name,
                    calories: calories,
                    status: status,
                    statusColor: statusColor,
                  ),
                  const SizedBox(height: 20),
                  if (isOpenFood) const OpenFoodWarningCard(),
                  const SizedBox(height: 20),
                  IngredientsBreakdownCard(
                    goodIngredients: goodIngredients,
                    badIngredients: badIngredients,
                  ),
                  const SizedBox(height: 20),
                  HealthAdvisoryCard(advice: advice),
                ],
              ),
            ),
          ),
          if (!isFromHistory)
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: const BoxDecoration(
                color: Colors.white,
                border:
                    Border(top: BorderSide(color: Color(0xFFECECEC), width: 1)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton(
                  onPressed: _isSaving
                      ? null
                      : () async {
                          final dynamic recordId = foodData['id'];
                          if (recordId != null) {
                            setState(() {
                              _isSaving = true;
                            });
                            try {
                              await FoodRepository.updateFoodIsEatStatus(
                                  recordId, true);
                              if (context.mounted) {
                                Navigator.pop(context, foodData);
                              }
                            } on ApiException catch (e) {
                              if (context.mounted) {
                                if (e is NetworkException) {
                                  DialogHelper.showNetworkErrorDialog(context,
                                      message: e.message);
                                } else {
                                  DialogHelper.showErrorSnackBar(
                                      context, e.message);
                                }
                              }
                            } catch (e) {
                              if (context.mounted) {
                                if (e is NetworkException ||
                                    e.toString().contains('SocketException')) {
                                  DialogHelper.showNetworkErrorDialog(context);
                                } else {
                                  final msg = e is ApiException
                                      ? e.message
                                      : e
                                          .toString()
                                          .replaceAll('Exception:', '')
                                          .trim();
                                  DialogHelper.showErrorSnackBar(
                                    context,
                                    msg.isNotEmpty
                                        ? msg
                                        : 'Failed to add to tracker. Please try again.',
                                  );
                                }
                              }
                            } finally {
                              if (mounted) {
                                setState(() {
                                  _isSaving = false;
                                });
                              }
                            }
                          } else {
                            Navigator.pop(context, foodData);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2ECC71),
                    foregroundColor: Colors.white,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Add to Daily Tracker',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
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

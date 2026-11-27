import '../datasources/food_remote_datasource.dart';

class FoodRepository {
  FoodRepository._();

  static Future<Map<String, dynamic>> analyzeFoodImage(
    String imagePath, [
    String? token,
  ]) =>
      FoodRemoteDataSource.analyzeFoodImage(imagePath, token);

  static Future<List<Map<String, dynamic>>> getFoodAnalysisHistory({
    String? isEat,
    String? date,
    String? token,
  }) =>
      FoodRemoteDataSource.getFoodAnalysisHistory(
        isEat: isEat,
        date: date,
        token: token,
      );

  static Future<Map<String, dynamic>> updateFoodIsEatStatus(
    dynamic id,
    bool isEat, [
    String? token,
  ]) =>
      FoodRemoteDataSource.updateFoodIsEatStatus(id, isEat, token);
}

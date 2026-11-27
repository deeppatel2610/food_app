import 'package:dio/dio.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../models/food_analysis_model.dart';

class FoodRemoteDataSource {
  FoodRemoteDataSource._();

  static Future<Map<String, dynamic>> analyzeFoodImage(String imagePath,
      [String? token]) async {
    if (imagePath.isEmpty) {
      throw ValidationException('No image path provided for analysis.');
    }

    try {
      final fileName = imagePath.split(RegExp(r'[/\\]')).last;
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: fileName,
        ),
      });

      final response = await ApiClient.dio.post(
        ApiEndpoints.foodAnalyze,
        data: formData,
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final responsePayload = responseData['data'] ?? {};
        final data = responsePayload['analysis'] ?? {};
        final isFood = data['isFood'] ?? data['is_food'] ?? false;
        if (!isFood) {
          final msg = data['message'] ??
              'The uploaded image does not appear to contain any food or food package.';
          throw ValidationException(msg);
        }

        final model = FoodAnalysisModel.fromJson(responsePayload);
        final foodData = model.toJson();
        final ingredients = data['ingredients'] ?? {};
        final List<dynamic> goodIngredients = ingredients['healthy'] ?? [];
        foodData['goodIngredients'] = goodIngredients;
        foodData['local_image_path'] = imagePath;
        foodData['scanned_at'] = DateTime.now().toIso8601String();

        return foodData;
      } else {
        final message = responseData['message'] ?? 'Failed to analyze image.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<List<Map<String, dynamic>>> getFoodAnalysisHistory({
    String? isEat,
    String? date,
    String? token,
  }) async {
    try {
      final response = await ApiClient.dio.get(
        ApiEndpoints.foodHistory,
        queryParameters: {
          if (isEat != null) 'isEat': isEat,
          if (date != null) 'date': date,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final rawData = responseData['data'];
        final List<dynamic> list;
        if (rawData is List) {
          list = rawData;
        } else if (rawData is Map) {
          list = rawData.values.toList();
        } else {
          list = [];
        }
        final List<Map<String, dynamic>> history = [];

        for (var item in list) {
          final data = item as Map<String, dynamic>;
          final model = FoodAnalysisModel.fromJson(data);
          final foodData = model.toJson();
          final ingredients = data['ingredients'] ?? {};
          final List<dynamic> goodIngredients = ingredients['healthy'] ?? [];
          foodData['goodIngredients'] = goodIngredients;
          history.add(foodData);
        }

        return history;
      } else {
        final message = responseData['message'] ??
            'Failed to retrieve food analysis history.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> updateFoodIsEatStatus(
    dynamic id,
    bool isEat, [
    String? token,
  ]) async {
    try {
      final response = await ApiClient.dio.patch(
        ApiEndpoints.foodHistoryItem(id),
        data: {
          'is_eat': isEat,
          'isEat': isEat,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final data = responseData['data'] ?? {};
        return data is Map<String, dynamic> ? data : {};
      } else {
        final message =
            responseData['message'] ?? 'Failed to update track status.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }
}

import '../datasources/workout_remote_datasource.dart';

class WorkoutRepository {
  WorkoutRepository._();

  static Future<List<Map<String, dynamic>>> getWorkoutTypes() =>
      WorkoutRemoteDataSource.getWorkoutTypes();

  static Future<Map<String, dynamic>> startWorkout(
    int workoutTypeId, {
    String status = 'in_progress',
  }) =>
      WorkoutRemoteDataSource.startWorkout(workoutTypeId, status: status);

  static Future<bool> saveWorkoutLocations(
    int workoutId,
    List<Map<String, dynamic>> locations,
  ) =>
      WorkoutRemoteDataSource.saveWorkoutLocations(workoutId, locations);

  static Future<Map<String, dynamic>> finishWorkoutSession(
    int workoutId,
    Map<String, dynamic> finishData,
  ) =>
      WorkoutRemoteDataSource.finishWorkoutSession(workoutId, finishData);

  static Future<bool> cancelWorkoutSession(int workoutId) =>
      WorkoutRemoteDataSource.cancelWorkoutSession(workoutId);

  static Future<Map<String, dynamic>> updateWorkoutStatus({
    required int workoutId,
    required String status,
    int? durationSeconds,
    double? distanceMeters,
    double? caloriesBurned,
    double? elevationGainMeters,
    double? averageSpeedMps,
    int? averagePaceSecPerKm,
    String? notes,
  }) =>
      WorkoutRemoteDataSource.updateWorkoutStatus(
        workoutId: workoutId,
        status: status,
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        caloriesBurned: caloriesBurned,
        elevationGainMeters: elevationGainMeters,
        averageSpeedMps: averageSpeedMps,
        averagePaceSecPerKm: averagePaceSecPerKm,
        notes: notes,
      );

  static Future<Map<String, dynamic>?> getActiveWorkout() =>
      WorkoutRemoteDataSource.getActiveWorkout();

  static Future<List<Map<String, dynamic>>> getWorkoutHistory() =>
      WorkoutRemoteDataSource.getWorkoutHistory();

  static Future<List<Map<String, dynamic>>> getWorkoutLocations(
          int workoutId) =>
      WorkoutRemoteDataSource.getWorkoutLocations(workoutId);
}

import 'package:flutter/material.dart';
import '../../profile/data/repositories/profile_repository.dart';
import '../data/models/user_model.dart';
import '../data/repositories/auth_repository.dart';

class UserProvider extends ChangeNotifier {
  UserModel? _user;
  double? _customCalorieTarget;
  bool _isLoading = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;

  double get calorieTarget {
    if (_customCalorieTarget != null) return _customCalorieTarget!;
    return _user?.calorieBudget ?? 2000.0;
  }

  void setUser(UserModel? user) {
    _user = user;
    notifyListeners();
  }

  void setCalorieTarget(double target) {
    _customCalorieTarget = target;
    notifyListeners();
  }

  Future<void> initializeUser() async {
    _isLoading = true;
    notifyListeners();
    try {
      final loggedIn = await AuthRepository.isLoggedIn();
      if (loggedIn) {
        final savedData = await AuthRepository.getSavedUserData();
        if (savedData != null) {
          _user = UserModel.fromJson(savedData);
        }
      }
    } catch (e) {
      debugPrint('Failed to initialize user provider: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await AuthRepository.login(email, password);
      final rawUser = response['user'] as Map<String, dynamic>;
      _user = UserModel.fromJson(rawUser);
      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> refreshUserDetails() async {
    if (_user?.id == null) return;
    try {
      final freshData = await ProfileRepository.getUserDetails(_user!.id);
      _user = UserModel.fromJson(freshData);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to refresh user details: $e');
    }
  }

  Future<Map<String, dynamic>> requestProfileUpdate({
    required String firstName,
    required String lastName,
    required int age,
    required double weight,
    required double height,
    required String bloodGroup,
    required String healthConditions,
    String? username,
    String? email,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = await AuthRepository.getStoredToken() ?? '';
      final updateData = <String, dynamic>{
        'first_name': firstName,
        'last_name': lastName,
        'age': age,
        'weight': weight,
        'height': height,
        'blood_group': bloodGroup,
        'health_problem': healthConditions,
      };
      if (username != null && username.isNotEmpty) {
        updateData['username'] = username;
      }
      if (email != null && email.isNotEmpty) {
        updateData['email'] = email;
      }

      final result = await ProfileRepository.requestProfileUpdate(
        updateData: updateData,
        token: token,
      );
      _isLoading = false;
      notifyListeners();
      return result;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<UserModel> verifyProfileUpdateOtp({
    String? otp,
    Map<String, dynamic>? payload,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = await AuthRepository.getStoredToken() ?? '';
      final result = await ProfileRepository.verifyProfileUpdateOtp(
        otp: otp,
        payload: payload,
        token: token,
      );
      final rawUser = (result['data'] is Map<String, dynamic>)
          ? result['data'] as Map<String, dynamic>
          : (result['user'] is Map<String, dynamic>
              ? result['user'] as Map<String, dynamic>
              : result);
      final updatedUser = UserModel.fromJson(rawUser);
      _user = updatedUser;
      _isLoading = false;
      notifyListeners();
      return updatedUser;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required int age,
    required double weight,
    required double height,
    required String bloodGroup,
    required String healthConditions,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updatedData = await ProfileRepository.editUserProfile(
        firstName: firstName,
        lastName: lastName,
        username: username,
        email: email,
        age: age,
        weight: weight,
        height: height,
        bloodGroup: bloodGroup,
        healthConditions: healthConditions,
      );
      _user = UserModel.fromJson(updatedData);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await AuthRepository.logout();
      _user = null;
      _customCalorieTarget = null;
    } catch (e) {
      debugPrint('Failed during logout in provider: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

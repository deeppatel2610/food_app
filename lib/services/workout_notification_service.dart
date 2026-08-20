import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'permission_service.dart';

class WorkoutNotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;

  // Active workout session reference in local app state
  static Map<String, dynamic>? activeSession;

  static bool get hasActiveSession => activeSession != null;

  static Future<void> init() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    try {
      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (details) {
          debugPrint('Notification clicked: ${details.payload}');
        },
      );
      _isInitialized = true;
    } catch (e) {
      debugPrint('Notification service initialization error: $e');
    }
  }

  static Future<void> showActiveWorkoutNotification({
    required String workoutName,
    String? status,
  }) async {
    await PermissionService.requestNotificationPermission();
    await init();

    const androidDetails = AndroidNotificationDetails(
      'workout_active_channel',
      'Active Workout Notifications',
      channelDescription:
          'Shows ongoing local status notification while a workout is in progress.',
      importance: Importance.high,
      priority: Priority.high,
      ongoing: true, // Keep notification visible while workout is running
      autoCancel: false,
    );

    const iosDetails = DarwinNotificationDetails();

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _notificationsPlugin.show(
        1001, // Notification ID
        'Active Workout: $workoutName',
        'Workout is currently in progress. Tap to open your session.',
        notificationDetails,
        payload: 'active_workout',
      );
    } catch (e) {
      debugPrint('Failed to show local workout notification: $e');
    }
  }

  static Future<void> cancelActiveWorkoutNotification() async {
    try {
      await _notificationsPlugin.cancel(1001);
    } catch (e) {
      debugPrint('Failed to cancel local workout notification: $e');
    }
  }
}

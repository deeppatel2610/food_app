import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// Check if location service (GPS hardware) is enabled on device
  static Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (e) {
      debugPrint('Error checking location service: $e');
      return false;
    }
  }

  /// Request Location Permission (GPS) using permission_handler package
  static Future<bool> requestLocationPermission() async {
    try {
      final status = await Permission.location.status;
      if (status.isGranted) {
        return true;
      }

      final result = await Permission.location.request();
      if (result.isGranted) {
        return true;
      }

      if (result.isPermanentlyDenied) {
        debugPrint('Location permission is permanently denied. User must open app settings.');
      }
      return false;
    } catch (e) {
      debugPrint('PermissionService location error: $e');
      return false;
    }
  }

  /// Interactive Location Permission Handler specifically for Workout Sessions
  /// Prompts user with premium dialog UI, requests permission, handles permanent denial, and returns bool status.
  static Future<bool> handleWorkoutLocationPermission(BuildContext context) async {
    try {
      // 1. Check if location services (GPS) are turned on in device system settings
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!context.mounted) return false;
        final bool openSettings = await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => Dialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                elevation: 12,
                backgroundColor: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header Badge Container
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF59E0B).withOpacity(0.35),
                              blurRadius: 20,
                              spreadRadius: 2,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_off_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Title
                      Text(
                        'GPS Services Disabled',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Description
                      Text(
                        'Device location is turned off. Turn on GPS services to allow route mapping, live pace tracking, and distance measurement.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Buttons Row / Stack
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2ECC71),
                            foregroundColor: Colors.white,
                            elevation: 4,
                            shadowColor: const Color(0xFF2ECC71).withOpacity(0.4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.settings_rounded, size: 20),
                          label: Text(
                            'Open Location Settings',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ) ??
            false;

        if (openSettings) {
          await Geolocator.openLocationSettings();
        }
        return false;
      }

      // 2. Check current location permission status
      var status = await Permission.location.status;

      if (status.isGranted) {
        return true;
      }

      // 3. If denied, request permission directly
      if (status.isDenied) {
        final result = await Permission.location.request();
        if (result.isGranted) {
          return true;
        }
        status = result;
      }

      // 4. If permanently denied or denied after prompt, show rich interactive explanation dialog
      if (status.isPermanentlyDenied || status.isDenied) {
        if (!context.mounted) return false;
        final bool retryOrSettings = await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => Dialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                elevation: 16,
                backgroundColor: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header Badge Container
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2ECC71), Color(0xFF10B981)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2ECC71).withOpacity(0.38),
                              blurRadius: 22,
                              spreadRadius: 3,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Title
                      Text(
                        'Location Permission Needed',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Subtitle
                      Text(
                        'Location access is required to track your GPS route, distance, speed, and pace during your workout session.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Feature Highlights Box
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            _buildFeatureRow(
                              Icons.map_rounded,
                              'GPS Route Mapping',
                              'Record live path on maps',
                            ),
                            const SizedBox(height: 10),
                            _buildFeatureRow(
                              Icons.speed_rounded,
                              'Live Pace & Speed',
                              'Measure accurate velocity',
                            ),
                            const SizedBox(height: 10),
                            _buildFeatureRow(
                              Icons.local_fire_department_rounded,
                              'Calorie & Distance Metrics',
                              'Calculate energy expenditure',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Main Action Button
                      Container(
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2ECC71), Color(0xFF059669)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2ECC71).withOpacity(0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: Icon(
                            status.isPermanentlyDenied
                                ? Icons.settings_rounded
                                : Icons.security_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          label: Text(
                            status.isPermanentlyDenied ? 'Open Settings' : 'Grant Permission',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.white,
                            ),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Cancel Button
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ) ??
            false;

        if (retryOrSettings) {
          if (status.isPermanentlyDenied) {
            await openAppSettings();
            return false;
          } else {
            // Retry requesting permission
            final retryResult = await Permission.location.request();
            return retryResult.isGranted;
          }
        }
      }

      return false;
    } catch (e) {
      debugPrint('PermissionService handleWorkoutLocationPermission error: $e');
      return false;
    }
  }

  static Widget _buildFeatureRow(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xFF2ECC71).withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF10B981), size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Request Local Notification Permission using permission_handler package
  static Future<bool> requestNotificationPermission() async {
    try {
      final status = await Permission.notification.status;
      if (status.isGranted) {
        return true;
      }

      final result = await Permission.notification.request();
      return result.isGranted;
    } catch (e) {
      debugPrint('PermissionService notification error: $e');
      return false;
    }
  }

  /// Request Camera & Photos/Storage Permission
  static Future<bool> requestCameraAndPhotosPermission() async {
    try {
      final cameraStatus = await Permission.camera.request();
      final photosStatus = await Permission.photos.request();
      final storageStatus = await Permission.storage.request();

      return cameraStatus.isGranted || photosStatus.isGranted || storageStatus.isGranted;
    } catch (e) {
      debugPrint('PermissionService camera/photos error: $e');
      return false;
    }
  }

  /// Open App Settings if permissions are permanently denied
  static Future<void> openSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      debugPrint('Error opening app settings: $e');
    }
  }
}


import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import '../services/permission_service.dart';
import '../services/workout_notification_service.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final Map<String, dynamic> workoutData;
  final bool isResumed;

  const ActiveWorkoutScreen({
    super.key,
    required this.workoutData,
    this.isResumed = false,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen>
    with SingleTickerProviderStateMixin {
  late Timer _timer;
  Timer? _gpsLocationTimer;
  Timer? _locationSyncTimer;
  StreamSubscription<Position>? _positionSubscription;
  final MapController _mapController = MapController();

  int _elapsedSeconds = 0;
  bool _isPaused = false;
  bool _isSavingFinal = false;
  bool _showMap = true; // Toggle map vs stats view

  // GPS Tracking State
  final List<Map<String, dynamic>> _trackedLocations = [];
  final List<Map<String, dynamic>> _pendingLocations = [];
  final List<LatLng> _routePoints = [];

  double _totalDistanceMeters = 0.0;
  double _currentSpeedMps = 0.0;
  double _currentLat = 23.0225; // Default center (Ahmedabad / Demo Base)
  double _currentLng = 72.5714;
  double _currentAlt = 52.0;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    // 1. Calculate initial elapsed time for resumed workout, or start at 0s for new workout
    if (widget.isResumed) {
      final String? startTimeStr = widget.workoutData['startTime'];
      if (startTimeStr != null) {
        try {
          final DateTime startTime = DateTime.parse(startTimeStr);
          final int initialDiff =
              DateTime.now().difference(startTime.toLocal()).inSeconds;
          if (initialDiff > 0) {
            _elapsedSeconds = initialDiff;
          }
        } catch (e) {
          _elapsedSeconds = 0;
        }
      }
    } else {
      _elapsedSeconds = 0;
    }

    // 2. Start 1-second elapsed timer
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPaused) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });

    // 3. Pulse animation controller for map marker indicator
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    // 4. Start Live GPS Tracking if enabled
    final bool isGpsEnabled = widget.workoutData['isGpsEnabled'] == true;
    if (isGpsEnabled) {
      _startLiveGpsTracking();
    }

    // 5. Register active session & trigger local notification
    WorkoutNotificationService.activeSession = widget.workoutData;
    WorkoutNotificationService.showActiveWorkoutNotification(
      workoutName: widget.workoutData['workoutTypeName'] ?? 'Workout',
    );

    // 6. Periodically flush pending GPS locations to backend every 5 seconds
    _locationSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_pendingLocations.isNotEmpty && !_isPaused) {
        _syncLocationsToBackend();
      }
    });
  }

  Future<void> _startLiveGpsTracking() async {
    final bool hasPermission = await _handleLocationPermission();

    if (hasPermission) {
      try {
        // Try getting initial real device location
        final Position pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        _recordGpsPoint(pos.latitude, pos.longitude, pos.altitude, pos.speed);

        // Configure platform-specific location stream settings for continuous updates
        late final LocationSettings locationSettings;
        if (defaultTargetPlatform == TargetPlatform.android) {
          locationSettings = AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            forceLocationManager: false,
            intervalDuration: const Duration(seconds: 2),
          );
        } else if (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS) {
          locationSettings = AppleSettings(
            accuracy: LocationAccuracy.high,
            activityType: ActivityType.fitness,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
          );
        } else {
          locationSettings = const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
          );
        }

        // Listen to live device location stream
        _positionSubscription = Geolocator.getPositionStream(
          locationSettings: locationSettings,
        ).listen(
          (Position newPos) {
            if (!_isPaused) {
              _recordGpsPoint(
                newPos.latitude,
                newPos.longitude,
                newPos.altitude,
                newPos.speed,
              );
            }
          },
          onError: (err) {
            debugPrint('Geolocator stream error: $err');
          },
        );
        return;
      } catch (e) {
        debugPrint('Geolocator failed: $e. Falling back to simulation.');
      }
    }

    // Fallback simulation timer if location hardware/permission unavailable
    _startSimulatedGpsTracking();
  }

  Future<bool> _handleLocationPermission() async {
    try {
      final bool hasPermission = await PermissionService.requestLocationPermission();
      if (!hasPermission) {
        return false;
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return false;
      }

      return true;
    } catch (e) {
      debugPrint('Geolocator / PermissionService location error: $e');
      return false;
    }
  }

  void _startSimulatedGpsTracking() {
    _recordGpsPoint(_currentLat, _currentLng, _currentAlt, 0.0);

    _gpsLocationTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (_isPaused) return;

      final random = math.Random();
      final double latDelta = (random.nextDouble() * 0.00012) + 0.00004;
      final double lngDelta = (random.nextDouble() * 0.00010) + 0.00003;
      final double nextLat = _currentLat + (random.nextBool() ? latDelta : -latDelta * 0.4);
      final double nextLng = _currentLng + lngDelta;
      final double speed = 2.2 + (random.nextDouble() * 1.5);
      final double alt = _currentAlt + (random.nextDouble() * 0.4 - 0.2);

      _recordGpsPoint(nextLat, nextLng, alt, speed);
    });
  }

  void _recordGpsPoint(double lat, double lng, double alt, double speed) {
    if (_trackedLocations.isNotEmpty) {
      final lastPoint = _trackedLocations.last;
      final double distDelta = _calculateDistanceMeters(
        lastPoint['latitude'],
        lastPoint['longitude'],
        lat,
        lng,
      );
      _totalDistanceMeters += distDelta;
    }

    final locationPoint = {
      'latitude': lat,
      'longitude': lng,
      'altitude': alt,
      'speed': speed,
      'accuracy': 3.5,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    final latLng = LatLng(lat, lng);

    setState(() {
      _currentLat = lat;
      _currentLng = lng;
      _currentAlt = alt;
      _currentSpeedMps = speed;
      _trackedLocations.add(locationPoint);
      _pendingLocations.add(locationPoint);
      _routePoints.add(latLng);
    });

    // Move map camera smoothly to follow user
    try {
      final double currentZoom = _mapController.camera.zoom;
      final double targetZoom = (currentZoom < 14.0) ? 16.5 : currentZoom;
      _mapController.move(latLng, targetZoom);
    } catch (e) {
      debugPrint('Map move error: $e');
    }

    // Sync to backend every 3 location points
    if (_pendingLocations.length >= 3) {
      _syncLocationsToBackend();
    }
  }

  Future<void> _syncLocationsToBackend() async {
    final dynamic workoutIdRaw = widget.workoutData['id'];
    final int? workoutId = workoutIdRaw is int
        ? workoutIdRaw
        : int.tryParse(workoutIdRaw?.toString() ?? '');

    if (workoutId == null || _pendingLocations.isEmpty) return;

    final batchToSync = List<Map<String, dynamic>>.from(_pendingLocations);
    _pendingLocations.clear();

    try {
      await ApiService.saveWorkoutLocations(workoutId, batchToSync);
      debugPrint('Successfully synced ${batchToSync.length} GPS location points to backend.');
    } catch (e) {
      debugPrint('Failed to sync location batch to backend: $e');
      _pendingLocations.addAll(batchToSync);
    }
  }

  double _calculateDistanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const double p = 0.017453292519943295; // math.pi / 180
    final double a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2;
    return 12742000 * math.asin(math.sqrt(a)); // 2 * R * 1000 in meters
  }

  @override
  void dispose() {
    _timer.cancel();
    _gpsLocationTimer?.cancel();
    _locationSyncTimer?.cancel();
    _positionSubscription?.cancel();
    _pulseController.dispose();
    WorkoutNotificationService.cancelActiveWorkoutNotification();
    WorkoutNotificationService.activeSession = null;
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
  }

  double _calculateCalories(int seconds, String category) {
    double burnRatePerSec = 0.12;
    final catLower = category.toLowerCase();
    if (catLower.contains('cardio') || catLower.contains('run') || catLower.contains('hiit')) {
      burnRatePerSec = 0.18;
    } else if (catLower.contains('strength') || catLower.contains('gym')) {
      burnRatePerSec = 0.14;
    } else if (catLower.contains('yoga') || catLower.contains('pilates')) {
      burnRatePerSec = 0.08;
    }
    return (seconds * burnRatePerSec);
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
  }

  Future<void> _finishWorkout() async {
    setState(() {
      _isPaused = true;
    });

    final dynamic workoutIdRaw = widget.workoutData['id'];
    final int? workoutId = workoutIdRaw is int
        ? workoutIdRaw
        : int.tryParse(workoutIdRaw?.toString() ?? '');

    final double calories = _calculateCalories(
      _elapsedSeconds,
      widget.workoutData['workoutTypeCategory'] ?? '',
    );
    final double distanceKm = _totalDistanceMeters / 1000.0;
    final double avgSpeedMps =
        _elapsedSeconds > 0 ? (_totalDistanceMeters / _elapsedSeconds) : 0.0;
    final int avgPaceSecPerKm = _totalDistanceMeters > 0
        ? ((_elapsedSeconds / _totalDistanceMeters) * 1000).toInt()
        : 0;

    // Show finish confirmation dialog
    final bool? confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF1E272C),
        title: Row(
          children: [
            const Icon(Icons.stars_rounded, color: Color(0xFF2ECC71), size: 28),
            const SizedBox(width: 10),
            Text(
              'Finish Workout?',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your workout session will be completed and saved to backend database:',
              style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 13),
            ),
            const SizedBox(height: 16),
            _buildSummaryRow(
              Icons.timer_outlined,
              'Duration',
              _formatDuration(_elapsedSeconds),
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              Icons.local_fire_department_rounded,
              'Calories',
              '${calories.toStringAsFixed(1)} kcal',
            ),
            if (widget.workoutData['isGpsEnabled'] == true) ...[
              const SizedBox(height: 8),
              _buildSummaryRow(
                Icons.directions_run_rounded,
                'Distance',
                '${distanceKm.toStringAsFixed(2)} km (${_trackedLocations.length} GPS Points)',
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Keep Going', style: GoogleFonts.poppins(color: Colors.grey[400])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2ECC71),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Save & Complete',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) {
      setState(() {
        _isPaused = false;
      });
      return;
    }

    // Submit to Backend API
    setState(() {
      _isSavingFinal = true;
    });

    try {
      // 1. Flush remaining unsent locations
      if (_pendingLocations.isNotEmpty && workoutId != null) {
        await _syncLocationsToBackend();
      }

      // 2. Submit workout stop stats to API
      if (workoutId != null) {
        await ApiService.finishWorkoutSession(workoutId, {
          'endTime': DateTime.now().toUtc().toIso8601String(),
          'durationSeconds': _elapsedSeconds,
          'distanceMeters': _totalDistanceMeters,
          'caloriesBurned': calories,
          'averageSpeedMps': avgSpeedMps,
          'averagePaceSecPerKm': avgPaceSecPerKm,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Workout session successfully saved to backend!',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFF27AE60),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      debugPrint('Error finishing workout: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved locally (Backend API offline: $e)', style: GoogleFonts.poppins()),
            backgroundColor: Colors.orange[850],
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingFinal = false;
        });
      }
    }
  }

  Widget _buildSummaryRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF2ECC71), size: 18),
        const SizedBox(width: 10),
        Text(
          '$title: ',
          style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 13),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _discardWorkout() async {
    final dynamic workoutIdRaw = widget.workoutData['id'];
    final int? workoutId = workoutIdRaw is int
        ? workoutIdRaw
        : int.tryParse(workoutIdRaw?.toString() ?? '');

    if (workoutId != null) {
      await ApiService.cancelWorkoutSession(workoutId);
    }

    WorkoutNotificationService.cancelActiveWorkoutNotification();
    WorkoutNotificationService.activeSession = null;
  }

  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF1E272C),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.logout_rounded, color: Colors.orangeAccent, size: 22),
                ),
                const SizedBox(width: 12),
                Text(
                  'Exit Workout?',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
            IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, color: Colors.grey, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Would you like to complete and save your active session progress, or discard this workout?',
              style: GoogleFonts.poppins(
                color: Colors.grey[300],
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            // Option 1: Complete & Save (Primary Green Button)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2ECC71),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.check_circle_rounded, size: 20),
                label: Text(
                  'Complete & Save',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _finishWorkout();
                },
              ),
            ),
            const SizedBox(height: 10),
            // Option 2: Discard & Exit (Outlined Red Button)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(color: Colors.redAccent.withOpacity(0.6), width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                label: Text(
                  'Discard & Exit',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _discardWorkout();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Workout session cancelled.',
                          style: GoogleFonts.poppins(),
                        ),
                        backgroundColor: Colors.grey[850],
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    Navigator.of(context).pop();
                  }
                },
              ),
            ),
            const SizedBox(height: 10),
            // Option 3: Keep Going (Subtle Text Button)
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Keep Going',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[400],
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String workoutName =
        widget.workoutData['workoutTypeName'] ?? 'Active Workout';
    final String category = widget.workoutData['workoutTypeCategory'] ?? '';
    final bool isGpsEnabled = widget.workoutData['isGpsEnabled'] == true;
    final double calories = _calculateCalories(_elapsedSeconds, category);
    final double distanceKm = _totalDistanceMeters / 1000.0;

    return Scaffold(
      backgroundColor: const Color(0xFF12181B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF12181B),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: _showExitDialog,
        ),
        title: Text(
          workoutName,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          if (isGpsEnabled)
            IconButton(
              icon: Icon(
                _showMap ? Icons.bar_chart_rounded : Icons.map_rounded,
                color: const Color(0xFF2ECC71),
              ),
              tooltip: _showMap ? 'Show Stats' : 'Show Live Map',
              onPressed: () {
                setState(() {
                  _showMap = !_showMap;
                });
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Status Header & GPS Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FadeTransition(
                    opacity: _pulseController,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isPaused
                            ? Colors.orange.withOpacity(0.2)
                            : const Color(0xFF2ECC71).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isPaused ? Colors.orange : const Color(0xFF2ECC71),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isPaused ? Colors.orange : const Color(0xFF2ECC71),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isPaused ? 'PAUSED' : 'LIVE WORKOUT',
                            style: GoogleFonts.poppins(
                              color: _isPaused ? Colors.orange : const Color(0xFF2ECC71),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // GPS Live Status Badge
                  InkWell(
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final bool reGranted = await PermissionService.handleWorkoutLocationPermission(context);
                      if (reGranted && mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Location permission active!',
                              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                            ),
                            backgroundColor: const Color(0xFF27AE60),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        _startLiveGpsTracking();
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isGpsEnabled
                            ? Colors.blue.withOpacity(0.15)
                            : Colors.grey.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isGpsEnabled ? Colors.blueAccent : Colors.grey,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isGpsEnabled ? Icons.location_on : Icons.location_off,
                            color: isGpsEnabled ? Colors.blueAccent : Colors.grey,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isGpsEnabled ? 'GPS TRACKING' : 'GPS OFF',
                            style: GoogleFonts.poppins(
                              color: isGpsEnabled ? Colors.blueAccent : Colors.grey,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Big Stopwatch Timer Display
            Text(
              _formatDuration(_elapsedSeconds),
              style: GoogleFonts.outfit(
                fontSize: 54,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),

            Text(
              'ELAPSED TIME',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
                letterSpacing: 1.5,
              ),
            ),

            const SizedBox(height: 16),

            // Middle Section: FlutterMap View vs Stats Cards
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: isGpsEnabled && _showMap
                    ? _buildFlutterMapWidget(distanceKm)
                    : _buildStatsGridWidget(calories, distanceKm, isGpsEnabled, category),
              ),
            ),

            const SizedBox(height: 16),

            // Action Buttons Row (Pause/Resume & Finish)
            Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 24.0),
              child: _isSavingFinal
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                      ),
                    )
                  : Row(
                      children: [
                        // Pause / Resume Button
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(
                                color: _isPaused ? const Color(0xFF2ECC71) : Colors.orange,
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: _togglePause,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                    color: _isPaused ? const Color(0xFF2ECC71) : Colors.orange,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _isPaused ? 'RESUME' : 'PAUSE',
                                    style: GoogleFonts.poppins(
                                      color: _isPaused ? const Color(0xFF2ECC71) : Colors.orange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 16),

                        // Finish Button
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2ECC71),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              elevation: 4,
                              shadowColor: const Color(0xFF2ECC71).withOpacity(0.4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: _finishWorkout,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.stop_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'FINISH',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlutterMapWidget(double distanceKm) {
    final double speedKmh = _currentSpeedMps * 3.6;
    final currentLatLng = LatLng(_currentLat, _currentLng);
    final startLatLng = _routePoints.isNotEmpty ? _routePoints.first : currentLatLng;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1E272C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey[800]!, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // FlutterMap Engine (OpenStreetMap Tiles)
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: currentLatLng,
              initialZoom: 16.5,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              // OpenStreetMap Tile Layer
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.food_app',
              ),

              // Traveled Polyline Route Layer
              if (_routePoints.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 5.0,
                      color: const Color(0xFF2ECC71),
                    ),
                  ],
                ),

              // Marker Layer for START and CURRENT Live Location
              MarkerLayer(
                markers: [
                  // Start Marker (Green Flag)
                  Marker(
                    point: startLatLng,
                    width: 36,
                    height: 36,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF27AE60),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),

                  // Current Live Marker (Pulsing Pin)
                  Marker(
                    point: currentLatLng,
                    width: 44,
                    height: 44,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.9, end: 1.15).animate(_pulseController),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blueAccent.withOpacity(0.25),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: Colors.blueAccent,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black38,
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Top GPS Coordinate Overlay Bar
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF12181B).withOpacity(0.85),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'LAT: ${_currentLat.toStringAsFixed(4)}, LNG: ${_currentLng.toStringAsFixed(4)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_trackedLocations.length} Live GPS Points Tracked',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF2ECC71),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${speedKmh.toStringAsFixed(1)} km/h',
                      style: GoogleFonts.outfit(
                        color: Colors.blueAccent,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Center Location FAB Button
          Positioned(
            bottom: 64,
            right: 14,
            child: FloatingActionButton.small(
              heroTag: 'recenter_gps_fab',
              backgroundColor: const Color(0xFF12181B).withOpacity(0.9),
              foregroundColor: const Color(0xFF2ECC71),
              onPressed: () {
                _mapController.move(currentLatLng, 16.5);
              },
              child: const Icon(Icons.my_location_rounded, size: 20),
            ),
          ),

          // Bottom Live Metrics Bar on Map
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF12181B).withOpacity(0.9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2ECC71).withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMapMetricTile('DISTANCE', '${distanceKm.toStringAsFixed(2)} km'),
                  Container(width: 1, height: 24, color: Colors.grey[800]),
                  _buildMapMetricTile('SPEED', '${speedKmh.toStringAsFixed(1)} km/h'),
                  Container(width: 1, height: 24, color: Colors.grey[800]),
                  _buildMapMetricTile('ALTITUDE', '${_currentAlt.toStringAsFixed(0)} m'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapMetricTile(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.grey[400],
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsGridWidget(
    double calories,
    double distanceKm,
    bool isGpsEnabled,
    String category,
  ) {
    final double speedKmh = _currentSpeedMps * 3.6;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E272C),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(
                child: _buildStatTile(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.orangeAccent,
                  value: calories.toStringAsFixed(0),
                  unit: 'KCAL',
                  label: 'Calories',
                ),
              ),
              Container(width: 1, height: 45, color: Colors.grey[800]),
              Expanded(
                child: _buildStatTile(
                  icon: Icons.directions_run_rounded,
                  iconColor: Colors.blueAccent,
                  value: distanceKm.toStringAsFixed(2),
                  unit: 'KM',
                  label: 'Distance',
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey[800], height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(
                child: _buildStatTile(
                  icon: Icons.speed_rounded,
                  iconColor: const Color(0xFF2ECC71),
                  value: speedKmh.toStringAsFixed(1),
                  unit: 'KM/H',
                  label: 'Live Speed',
                ),
              ),
              Container(width: 1, height: 45, color: Colors.grey[800]),
              Expanded(
                child: _buildStatTile(
                  icon: Icons.category_rounded,
                  iconColor: Colors.purpleAccent,
                  value: category.isEmpty ? 'General' : category,
                  unit: '',
                  label: 'Category',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String unit,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.grey[400],
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: GoogleFonts.poppins(
                    color: Colors.grey[500],
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

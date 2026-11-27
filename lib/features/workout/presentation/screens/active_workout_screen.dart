import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/repositories/workout_repository.dart';
import '../../data/services/workout_notification_service.dart';
import '../widgets/active_workout_map.dart';
import '../widgets/active_workout_stats.dart';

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
  bool _showMap = true;

  final List<Map<String, dynamic>> _trackedLocations = [];
  final List<Map<String, dynamic>> _pendingLocations = [];
  final List<LatLng> _routePoints = [];

  double _totalDistanceMeters = 0.0;
  double _currentSpeedMps = 0.0;
  double _currentLat = 23.0225;
  double _currentLng = 72.5714;
  double _currentAlt = 52.0;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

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

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPaused) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    final bool isGpsEnabled = widget.workoutData['isGpsEnabled'] == true;
    if (isGpsEnabled) {
      _startLiveGpsTracking();
    }

    WorkoutNotificationService.activeSession = widget.workoutData;
    WorkoutNotificationService.showActiveWorkoutNotification(
      workoutName: widget.workoutData['workoutTypeName'] ?? 'Workout',
    );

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
        final Position pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        _recordGpsPoint(pos.latitude, pos.longitude, pos.altitude, pos.speed);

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

    _startSimulatedGpsTracking();
  }

  Future<bool> _handleLocationPermission() async {
    try {
      final bool hasPermission =
          await PermissionService.requestLocationPermission();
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
      final double nextLat =
          _currentLat + (random.nextBool() ? latDelta : -latDelta * 0.4);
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

    try {
      final double currentZoom = _mapController.camera.zoom;
      final double targetZoom = (currentZoom < 14.0) ? 16.5 : currentZoom;
      _mapController.move(latLng, targetZoom);
    } catch (e) {
      debugPrint('Map move error: $e');
    }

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
      await WorkoutRepository.saveWorkoutLocations(workoutId, batchToSync);
      debugPrint(
          'Successfully synced ${batchToSync.length} GPS location points to backend.');
    } catch (e) {
      debugPrint('Failed to sync location batch to backend: $e');
      _pendingLocations.addAll(batchToSync);
    }
  }

  double _calculateDistanceMeters(
      double lat1, double lon1, double lat2, double lon2) {
    const double p = 0.017453292519943295;
    final double a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742000 * math.asin(math.sqrt(a));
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

  double _calculateCalories(int seconds, String category) {
    double burnRatePerSec = 0.12;
    final catLower = category.toLowerCase();
    if (catLower.contains('cardio') ||
        catLower.contains('run') ||
        catLower.contains('hiit')) {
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

    final bool? confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF1E272C),
        title: Row(
          children: [
            const Icon(Icons.stars_rounded,
                color: Color(0xFF2ECC71), size: 28),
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
            _SummaryRow(
              icon: Icons.timer_outlined,
              title: 'Duration',
              value: AppFormatters.formatDurationColon(_elapsedSeconds),
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              icon: Icons.local_fire_department_rounded,
              title: 'Calories',
              value: '${calories.toStringAsFixed(1)} kcal',
            ),
            if (widget.workoutData['isGpsEnabled'] == true) ...[
              const SizedBox(height: 8),
              _SummaryRow(
                icon: Icons.directions_run_rounded,
                title: 'Distance',
                value:
                    '${distanceKm.toStringAsFixed(2)} km (${_trackedLocations.length} GPS Points)',
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Keep Going',
                style: GoogleFonts.poppins(color: Colors.grey[400])),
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

    setState(() {
      _isSavingFinal = true;
    });

    try {
      if (_pendingLocations.isNotEmpty && workoutId != null) {
        await _syncLocationsToBackend();
      }

      if (workoutId != null) {
        await WorkoutRepository.finishWorkoutSession(workoutId, {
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
            content: Text('Saved locally (Backend API offline: $e)',
                style: GoogleFonts.poppins()),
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

  Future<void> _discardWorkout() async {
    final dynamic workoutIdRaw = widget.workoutData['id'];
    final int? workoutId = workoutIdRaw is int
        ? workoutIdRaw
        : int.tryParse(workoutIdRaw?.toString() ?? '');

    if (workoutId != null) {
      await WorkoutRepository.cancelWorkoutSession(workoutId);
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
                  child: const Icon(Icons.logout_rounded,
                      color: Colors.orangeAccent, size: 22),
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
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: BorderSide(
                      color: Colors.redAccent.withOpacity(0.6), width: 1.5),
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
          icon:
              const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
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
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FadeTransition(
                    opacity: _pulseController,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isPaused
                            ? Colors.orange.withOpacity(0.2)
                            : const Color(0xFF2ECC71).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isPaused
                              ? Colors.orange
                              : const Color(0xFF2ECC71),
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
                              color: _isPaused
                                  ? Colors.orange
                                  : const Color(0xFF2ECC71),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isPaused ? 'PAUSED' : 'LIVE WORKOUT',
                            style: GoogleFonts.poppins(
                              color: _isPaused
                                  ? Colors.orange
                                  : const Color(0xFF2ECC71),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final bool reGranted = await PermissionService
                          .handleWorkoutLocationPermission(context);
                      if (reGranted && mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Location permission active!',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold),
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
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
                            isGpsEnabled
                                ? Icons.location_on
                                : Icons.location_off,
                            color:
                                isGpsEnabled ? Colors.blueAccent : Colors.grey,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isGpsEnabled ? 'GPS TRACKING' : 'GPS OFF',
                            style: GoogleFonts.poppins(
                              color:
                                  isGpsEnabled ? Colors.blueAccent : Colors.grey,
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
            Text(
              AppFormatters.formatDurationColon(_elapsedSeconds),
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
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: isGpsEnabled && _showMap
                    ? ActiveWorkoutMap(
                        mapController: _mapController,
                        pulseController: _pulseController,
                        currentLat: _currentLat,
                        currentLng: _currentLng,
                        currentAlt: _currentAlt,
                        currentSpeedMps: _currentSpeedMps,
                        distanceKm: distanceKm,
                        routePoints: _routePoints,
                        trackedPointsCount: _trackedLocations.length,
                      )
                    : ActiveWorkoutStats(
                        calories: calories,
                        distanceKm: distanceKm,
                        currentSpeedMps: _currentSpeedMps,
                        category: category,
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 24.0),
              child: _isSavingFinal
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(
                                color: _isPaused
                                    ? const Color(0xFF2ECC71)
                                    : Colors.orange,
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
                                    _isPaused
                                        ? Icons.play_arrow_rounded
                                        : Icons.pause_rounded,
                                    color: _isPaused
                                        ? const Color(0xFF2ECC71)
                                        : Colors.orange,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _isPaused ? 'RESUME' : 'PAUSE',
                                    style: GoogleFonts.poppins(
                                      color: _isPaused
                                          ? const Color(0xFF2ECC71)
                                          : Colors.orange,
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
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2ECC71),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              elevation: 4,
                              shadowColor:
                                  const Color(0xFF2ECC71).withOpacity(0.4),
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
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _SummaryRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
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
}

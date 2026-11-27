import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/repositories/workout_repository.dart';
import '../widgets/workout_metric_tiles.dart';

class WorkoutDetailScreen extends StatefulWidget {
  final Map<String, dynamic> workout;

  const WorkoutDetailScreen({
    super.key,
    required this.workout,
  });

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  final MapController _mapController = MapController();
  List<LatLng> _routePoints = [];
  bool _isLoadingLocations = true;

  @override
  void initState() {
    super.initState();
    _fetchRouteLocations();
  }

  Future<void> _fetchRouteLocations() async {
    final dynamic workoutIdRaw = widget.workout['id'] ??
        widget.workout['workoutId'] ??
        widget.workout['workout_id'];
    final int? workoutId = workoutIdRaw is int
        ? workoutIdRaw
        : int.tryParse(workoutIdRaw?.toString() ?? '');

    List<dynamic> locations = [];

    final embeddedLocs = widget.workout['locations'] ??
        widget.workout['Locations'] ??
        widget.workout['workout_locations'];
    if (embeddedLocs is List && embeddedLocs.isNotEmpty) {
      locations = embeddedLocs;
    } else if (workoutId != null) {
      locations = await WorkoutRepository.getWorkoutLocations(workoutId);
    }

    if (mounted) {
      final List<LatLng> parsedPoints = [];
      for (var loc in locations) {
        if (loc is Map) {
          final dynamic rawLat = loc['latitude'] ?? loc['lat'];
          final dynamic rawLng = loc['longitude'] ?? loc['lng'] ?? loc['lon'];
          final double? lat = rawLat is num
              ? rawLat.toDouble()
              : double.tryParse(rawLat?.toString() ?? '');
          final double? lng = rawLng is num
              ? rawLng.toDouble()
              : double.tryParse(rawLng?.toString() ?? '');
          if (lat != null && lng != null && (lat != 0 || lng != 0)) {
            parsedPoints.add(LatLng(lat, lng));
          }
        }
      }

      setState(() {
        _routePoints = parsedPoints;
        _isLoadingLocations = false;
      });

      if (parsedPoints.isNotEmpty) {
        try {
          _mapController.move(parsedPoints.first, 15.5);
        } catch (e) {
          debugPrint('Map controller move error: $e');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String name = widget.workout['workoutTypeName'] ??
        widget.workout['workout_type_name'] ??
        'Workout Session';
    final String category = widget.workout['workoutTypeCategory'] ??
        widget.workout['workout_type_category'] ??
        'Fitness';
    final String status = widget.workout['status'] ?? 'completed';
    final String startTime =
        widget.workout['startTime'] ?? widget.workout['start_time'] ?? '';

    final int durationSec = AppFormatters.parseInt(
        widget.workout['durationSeconds'] ??
            widget.workout['duration_seconds']);
    final num distMetersNum = AppFormatters.parseNum(
        widget.workout['distanceMeters'] ?? widget.workout['distance_meters']);
    final num caloriesNum = AppFormatters.parseNum(
        widget.workout['caloriesBurned'] ?? widget.workout['calories_burned']);
    final num avgSpeedNum = AppFormatters.parseNum(
        widget.workout['averageSpeedMps'] ??
            widget.workout['average_speed_mps']);
    final num avgPaceNum = AppFormatters.parseNum(
        widget.workout['averagePaceSecPerKm'] ??
            widget.workout['average_pace_sec_per_km']);
    final num elevationNum = AppFormatters.parseNum(
        widget.workout['elevationGainMeters'] ??
            widget.workout['elevation_gain_meters']);

    final double distanceKm = distMetersNum.toDouble() / 1000.0;
    final double calories = caloriesNum.toDouble();
    final double avgSpeedKmh = avgSpeedNum.toDouble() * 3.6;
    final int avgPaceSec = avgPaceNum.toInt();
    final int paceMin = avgPaceSec ~/ 60;
    final int paceSec = avgPaceSec % 60;
    final String paceStr =
        '$paceMin\'${paceSec.toString().padLeft(2, '0')}"/km';

    final dynamic rawGps =
        widget.workout['isGpsEnabled'] ?? widget.workout['is_gps_enabled'];
    final bool isGpsEnabled = rawGps == true ||
        rawGps == 1 ||
        rawGps?.toString() == 'true' ||
        rawGps?.toString() == '1' ||
        _routePoints.isNotEmpty ||
        _isLoadingLocations;
    final LatLng centerPoint = _routePoints.isNotEmpty
        ? _routePoints.first
        : const LatLng(37.4220, -122.0840);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Color(0xFF1E272C)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Workout Details',
          style: GoogleFonts.outfit(
            color: const Color(0xFF1E272C),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isGpsEnabled)
              Container(
                height: 280,
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: centerPoint,
                          initialZoom: _routePoints.isNotEmpty ? 15.5 : 14.0,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.food_app',
                          ),
                          if (_routePoints.isNotEmpty) ...[
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 5.0,
                                  color: const Color(0xFF2ECC71),
                                ),
                              ],
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: _routePoints.first,
                                  width: 36,
                                  height: 36,
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF2ECC71),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.flag_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                if (_routePoints.length > 1)
                                  Marker(
                                    point: _routePoints.last,
                                    width: 36,
                                    height: 36,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.redAccent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.location_on_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      if (_isLoadingLocations)
                        Container(
                          color: Colors.black26,
                          child: const Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF2ECC71)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF2ECC71), Color(0xFF27AE60)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: const Color(0xFF1E272C),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Category: $category',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey[500],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.formatDateTime(
                              startTime,
                              fallback: 'N/A',
                              separator: ' at ',
                            ),
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: status.toLowerCase() == 'completed'
                            ? const Color(0xFF2ECC71).withOpacity(0.12)
                            : Colors.orange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: status.toLowerCase() == 'completed'
                              ? const Color(0xFF27AE60)
                              : Colors.orange[800],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Performance Breakdown',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.6,
                    children: [
                      WorkoutDetailMetricCard(
                        icon: Icons.timer_outlined,
                        iconColor: Colors.blueAccent,
                        title: 'Duration',
                        value: AppFormatters.formatDurationHuman(durationSec),
                      ),
                      WorkoutDetailMetricCard(
                        icon: Icons.local_fire_department_rounded,
                        iconColor: Colors.orangeAccent,
                        title: 'Calories Burned',
                        value: '${calories.toStringAsFixed(0)} kcal',
                      ),
                      WorkoutDetailMetricCard(
                        icon: Icons.directions_run_rounded,
                        iconColor: const Color(0xFF2ECC71),
                        title: 'Distance',
                        value: '${distanceKm.toStringAsFixed(2)} km',
                      ),
                      WorkoutDetailMetricCard(
                        icon: Icons.speed_rounded,
                        iconColor: Colors.purpleAccent,
                        title: 'Average Speed',
                        value: '${avgSpeedKmh.toStringAsFixed(1)} km/h',
                      ),
                      WorkoutDetailMetricCard(
                        icon: Icons.directions_walk_rounded,
                        iconColor: Colors.teal,
                        title: 'Average Pace',
                        value: paceStr,
                      ),
                      WorkoutDetailMetricCard(
                        icon: Icons.filter_hdr_rounded,
                        iconColor: Colors.amber[700]!,
                        title: 'Elevation Gain',
                        value: '${elevationNum.toStringAsFixed(0)} m',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

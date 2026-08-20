import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';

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

    // 1. Check if locations list is already embedded in widget.workout
    final embeddedLocs = widget.workout['locations'] ??
        widget.workout['Locations'] ??
        widget.workout['workout_locations'];
    if (embeddedLocs is List && embeddedLocs.isNotEmpty) {
      locations = embeddedLocs;
    } else if (workoutId != null) {
      // 2. Fetch from backend API
      locations = await ApiService.getWorkoutLocations(workoutId);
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

  String _formatDuration(int seconds) {
    final int hours = seconds ~/ 3600;
    final int minutes = (seconds % 3600) ~/ 60;
    final int secs = seconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m ${secs}s';
    } else if (minutes > 0) {
      return '${minutes}m ${secs}s';
    } else {
      return '${secs}s';
    }
  }

  String _formatDate(String? isoString) {
    if (isoString == null || isoString.isEmpty) return 'N/A';
    try {
      final DateTime dt = DateTime.parse(isoString).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} at ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return isoString;
    }
  }

  num _parseNum(dynamic val, [num defaultValue = 0]) {
    if (val == null) return defaultValue;
    if (val is num) return val;
    if (val is String) {
      return num.tryParse(val) ?? defaultValue;
    }
    return defaultValue;
  }

  int _parseInt(dynamic val, [int defaultValue = 0]) {
    if (val == null) return defaultValue;
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is String) {
      return int.tryParse(val) ?? double.tryParse(val)?.toInt() ?? defaultValue;
    }
    return defaultValue;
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

    final int durationSec = _parseInt(widget.workout['durationSeconds'] ??
        widget.workout['duration_seconds']);
    final num distMetersNum = _parseNum(widget.workout['distanceMeters'] ??
        widget.workout['distance_meters']);
    final num caloriesNum = _parseNum(widget.workout['caloriesBurned'] ??
        widget.workout['calories_burned']);
    final num avgSpeedNum = _parseNum(widget.workout['averageSpeedMps'] ??
        widget.workout['average_speed_mps']);
    final num avgPaceNum = _parseNum(widget.workout['averagePaceSecPerKm'] ??
        widget.workout['average_pace_sec_per_km']);
    final num elevationNum = _parseNum(widget.workout['elevationGainMeters'] ??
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
            // A. Map View Section (If GPS route points exist or GPS enabled)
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
                                // Start Marker Flag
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
                                // End Marker Pin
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

            // B. Header Card (Workout Name, Category, Status, Date)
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
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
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
                            _formatDate(startTime),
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

            // C. Metrics Grid Section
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
                      _buildDetailMetricCard(
                        icon: Icons.timer_outlined,
                        iconColor: Colors.blueAccent,
                        title: 'Duration',
                        value: _formatDuration(durationSec),
                      ),
                      _buildDetailMetricCard(
                        icon: Icons.local_fire_department_rounded,
                        iconColor: Colors.orangeAccent,
                        title: 'Calories Burned',
                        value: '${calories.toStringAsFixed(0)} kcal',
                      ),
                      _buildDetailMetricCard(
                        icon: Icons.directions_run_rounded,
                        iconColor: const Color(0xFF2ECC71),
                        title: 'Distance',
                        value: '${distanceKm.toStringAsFixed(2)} km',
                      ),
                      _buildDetailMetricCard(
                        icon: Icons.speed_rounded,
                        iconColor: Colors.purpleAccent,
                        title: 'Average Speed',
                        value: '${avgSpeedKmh.toStringAsFixed(1)} km/h',
                      ),
                      _buildDetailMetricCard(
                        icon: Icons.directions_walk_rounded,
                        iconColor: Colors.teal,
                        title: 'Average Pace',
                        value: paceStr,
                      ),
                      _buildDetailMetricCard(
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

  Widget _buildDetailMetricCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Colors.grey[500],
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: GoogleFonts.outfit(
              color: const Color(0xFF1E272C),
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

class ActiveWorkoutMap extends StatelessWidget {
  final MapController mapController;
  final AnimationController pulseController;
  final double currentLat;
  final double currentLng;
  final double currentAlt;
  final double currentSpeedMps;
  final double distanceKm;
  final List<LatLng> routePoints;
  final int trackedPointsCount;

  const ActiveWorkoutMap({
    super.key,
    required this.mapController,
    required this.pulseController,
    required this.currentLat,
    required this.currentLng,
    required this.currentAlt,
    required this.currentSpeedMps,
    required this.distanceKm,
    required this.routePoints,
    required this.trackedPointsCount,
  });

  @override
  Widget build(BuildContext context) {
    final double speedKmh = currentSpeedMps * 3.6;
    final currentLatLng = LatLng(currentLat, currentLng);
    final startLatLng =
        routePoints.isNotEmpty ? routePoints.first : currentLatLng;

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
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: currentLatLng,
              initialZoom: 16.5,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.food_app',
              ),
              if (routePoints.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: routePoints,
                      strokeWidth: 5.0,
                      color: const Color(0xFF2ECC71),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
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
                  Marker(
                    point: currentLatLng,
                    width: 44,
                    height: 44,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.9, end: 1.15)
                          .animate(pulseController),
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
                              border:
                                  Border.all(color: Colors.white, width: 3),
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
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                        'LAT: ${currentLat.toStringAsFixed(4)}, LNG: ${currentLng.toStringAsFixed(4)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$trackedPointsCount Live GPS Points Tracked',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF2ECC71),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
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
          Positioned(
            bottom: 64,
            right: 14,
            child: FloatingActionButton.small(
              heroTag: 'recenter_gps_fab',
              backgroundColor: const Color(0xFF12181B).withOpacity(0.9),
              foregroundColor: const Color(0xFF2ECC71),
              onPressed: () {
                mapController.move(currentLatLng, 16.5);
              },
              child: const Icon(Icons.my_location_rounded, size: 20),
            ),
          ),
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF12181B).withOpacity(0.9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFF2ECC71).withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MapMetricTile(
                      label: 'DISTANCE',
                      value: '${distanceKm.toStringAsFixed(2)} km'),
                  Container(width: 1, height: 24, color: Colors.grey[800]),
                  _MapMetricTile(
                      label: 'SPEED',
                      value: '${speedKmh.toStringAsFixed(1)} km/h'),
                  Container(width: 1, height: 24, color: Colors.grey[800]),
                  _MapMetricTile(
                      label: 'ALTITUDE',
                      value: '${currentAlt.toStringAsFixed(0)} m'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapMetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MapMetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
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
}

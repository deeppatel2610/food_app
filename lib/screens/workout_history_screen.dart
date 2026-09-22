import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../services/workout_notification_service.dart';
import '../utils/dialog_helper.dart';
import 'workout_detail_screen.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  List<Map<String, dynamic>> _historyList = [];
  bool _isLoading = true;
  bool _filterCurrentMonthOnly = true; // Default: show current month's workouts
  int? _updatingWorkoutId;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _completeWorkoutFromHistory(Map<String, dynamic> item) async {
    final dynamic rawId = item['id'] ?? item['workoutId'] ?? item['workout_id'];
    final int? workoutId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (workoutId == null) return;

    final String workoutTitle = item['workoutTypeName'] ??
        item['workout_type_name'] ??
        'Workout Session';

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: const Color(0xFF1E272C),
        title: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF2ECC71), size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Complete Workout',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Mark "$workoutTitle" as completed? This will update its status in your records.',
          style: GoogleFonts.poppins(color: Colors.grey[300], fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.grey[400])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2ECC71),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Mark Complete',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _updatingWorkoutId = workoutId;
    });

    try {
      await ApiService.updateWorkoutStatus(
        workoutId: workoutId,
        status: 'completed',
      );

      // If this session is the active notification session, clear it
      final active = WorkoutNotificationService.activeSession;
      final dynamic activeId = active?['id'] ?? active?['workoutId'];
      if (activeId == workoutId) {
        await WorkoutNotificationService.cancelActiveWorkoutNotification();
        WorkoutNotificationService.activeSession = null;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Workout status updated to Completed!',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF27AE60),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
      }

      // Refresh list to update UI
      await _fetchHistory();
    } catch (e) {
      debugPrint('Error updating workout status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to complete workout: $e', style: GoogleFonts.poppins()),
            backgroundColor: Colors.red[850],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _updatingWorkoutId = null;
        });
      }
    }
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final history = await ApiService.getWorkoutHistory();
      setState(() {
        _historyList = history;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      debugPrint('Failed to load workout history: $e');
      if (mounted) {
        final isNetworkError = e.toString().contains('NetworkException') ||
            e.toString().contains('SocketException');
        if (isNetworkError) {
          DialogHelper.showNetworkErrorDialog(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to load history: $e', style: GoogleFonts.poppins()),
              backgroundColor: Colors.red[850],
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  List<Map<String, dynamic>> get _filteredHistoryList {
    if (!_filterCurrentMonthOnly) return _historyList;
    final now = DateTime.now();
    return _historyList.where((item) {
      final String? startTimeStr = item['startTime'] ?? item['start_time'] ?? item['created_at'];
      if (startTimeStr == null || startTimeStr.isEmpty) return true;
      try {
        final DateTime dt = DateTime.parse(startTimeStr).toLocal();
        return dt.year == now.year && dt.month == now.month;
      } catch (_) {
        return true;
      }
    }).toList();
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
    if (isoString == null || isoString.isEmpty) return 'Recent';
    try {
      final DateTime dt = DateTime.parse(isoString).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return isoString;
    }
  }

  String _getCurrentMonthName() {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    final now = DateTime.now();
    return '${months[now.month - 1]} ${now.year}';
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
    final filteredList = _filteredHistoryList;
    int totalWorkouts = filteredList.length;
    double totalDistanceKm = 0.0;
    double totalCalories = 0.0;

    for (var item in filteredList) {
      final distRaw = item['distanceMeters'] ?? item['distance_meters'];
      final calRaw = item['caloriesBurned'] ?? item['calories_burned'];
      final double dist = _parseNum(distRaw).toDouble();
      final double cal = _parseNum(calRaw).toDouble();
      totalDistanceKm += (dist / 1000.0);
      totalCalories += cal;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF1E272C)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Workout History',
          style: GoogleFonts.outfit(
            color: const Color(0xFF1E272C),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: const Color(0xFF2ECC71),
        onRefresh: _fetchHistory,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                ),
              )
            : CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // A. Month Filter Segmented Control
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFEFF4),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _filterCurrentMonthOnly = true;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _filterCurrentMonthOnly
                                        ? const Color(0xFF2ECC71)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: _filterCurrentMonthOnly
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFF2ECC71).withOpacity(0.35),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.calendar_month_rounded,
                                        size: 16,
                                        color: _filterCurrentMonthOnly
                                            ? Colors.white
                                            : const Color(0xFF7F8C8D),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'This Month',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: _filterCurrentMonthOnly
                                              ? Colors.white
                                              : const Color(0xFF7F8C8D),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _filterCurrentMonthOnly = false;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: !_filterCurrentMonthOnly
                                        ? const Color(0xFF1E272C)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: !_filterCurrentMonthOnly
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.2),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 16,
                                        color: !_filterCurrentMonthOnly
                                            ? Colors.white
                                            : const Color(0xFF7F8C8D),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'All Workouts',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: !_filterCurrentMonthOnly
                                              ? Colors.white
                                              : const Color(0xFF7F8C8D),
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
                    ),
                  ),

                  // B. Overall Summary Header Card
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1E272C), Color(0xFF2C3E50)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    _filterCurrentMonthOnly
                                        ? 'Monthly Summary (${_getCurrentMonthName()})'
                                        : 'All Time Summary',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      color: Colors.grey[400],
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2ECC71).withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '$totalWorkouts Workouts',
                                        style: GoogleFonts.poppins(
                                          color: const Color(0xFF2ECC71),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Expanded(
                                  child: _buildSummaryTile(
                                    icon: Icons.directions_run_rounded,
                                    iconColor: Colors.blueAccent,
                                    value: totalDistanceKm.toStringAsFixed(2),
                                    unit: 'KM',
                                    label: 'Total Distance',
                                  ),
                                ),
                                Container(width: 1, height: 40, color: Colors.grey[700]),
                                Expanded(
                                  child: _buildSummaryTile(
                                    icon: Icons.local_fire_department_rounded,
                                    iconColor: Colors.orangeAccent,
                                    value: totalCalories.toStringAsFixed(0),
                                    unit: 'KCAL',
                                    label: 'Calories Burned',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // C. Section Title
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 4.0),
                      child: Text(
                        _filterCurrentMonthOnly
                            ? '${_getCurrentMonthName()} Sessions'
                            : 'All Past Sessions',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E272C),
                        ),
                      ),
                    ),
                  ),

                  // D. History Items List vs Empty State
                  if (filteredList.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60.0, horizontal: 24.0),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: 64,
                                color: Colors.grey[300],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _filterCurrentMonthOnly
                                    ? 'No workouts recorded in ${_getCurrentMonthName()}.'
                                    : 'No workout history found.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey[600],
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Start a workout session to view your progress log here!',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  color: Colors.grey[400],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final item = filteredList[index];
                            final String name = item['workoutTypeName'] ??
                                item['workout_type_name'] ??
                                'Workout Session';
                            final String status = item['status'] ?? 'completed';
                            final String startTime =
                                item['startTime'] ?? item['start_time'] ?? '';
                            final int durationSec =
                                _parseInt(item['durationSeconds'] ?? item['duration_seconds']);
                            final num distMetersNum =
                                _parseNum(item['distanceMeters'] ?? item['distance_meters']);
                            final num caloriesNum =
                                _parseNum(item['caloriesBurned'] ?? item['calories_burned']);

                            final double distanceKm = distMetersNum.toDouble() / 1000.0;
                            final double calories = caloriesNum.toDouble();

                            final dynamic rawId = item['id'] ?? item['workoutId'] ?? item['workout_id'];
                            final int? workoutId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
                            final bool isInProgress = status.toLowerCase() == 'in_progress' ||
                                status.toLowerCase() == 'inprosses' ||
                                status.toLowerCase() == 'in_process' ||
                                status.toLowerCase() == 'inprogress';

                            return GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => WorkoutDetailScreen(workout: item),
                                  ),
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 14.0),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isInProgress ? const Color(0xFFF39C12).withOpacity(0.5) : Colors.grey[200]!,
                                    width: isInProgress ? 1.5 : 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isInProgress
                                          ? const Color(0xFFF39C12).withOpacity(0.08)
                                          : Colors.black.withOpacity(0.03),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Row 1: Icon, Title, Date, Arrow
                                      Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: isInProgress
                                                  ? Colors.orange.withOpacity(0.12)
                                                  : const Color(0xFF2ECC71).withOpacity(0.1),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              isInProgress
                                                  ? Icons.run_circle_outlined
                                                  : Icons.fitness_center_rounded,
                                              color: isInProgress
                                                  ? Colors.orange[800]
                                                  : const Color(0xFF27AE60),
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  name,
                                                  style: GoogleFonts.poppins(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15,
                                                    color: const Color(0xFF1E272C),
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _formatDate(startTime),
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    color: Colors.grey[500],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // Status Chip
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: status.toLowerCase() == 'completed'
                                                  ? const Color(0xFF2ECC71).withOpacity(0.12)
                                                  : Colors.orange.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              isInProgress ? 'IN PROGRESS' : status.toUpperCase(),
                                              style: GoogleFonts.poppins(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.bold,
                                                color: status.toLowerCase() == 'completed'
                                                    ? const Color(0xFF27AE60)
                                                    : Colors.orange[800],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            size: 14,
                                            color: Colors.grey[400],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Divider(color: Colors.grey[150], height: 1),
                                      const SizedBox(height: 14),

                                      // Row 2: Metrics Grid
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                                        children: [
                                          _buildCardMetric(
                                            Icons.timer_outlined,
                                            'Duration',
                                            _formatDuration(durationSec),
                                          ),
                                          _buildCardMetric(
                                            Icons.local_fire_department_rounded,
                                            'Calories',
                                            '${calories.toStringAsFixed(0)} kcal',
                                          ),
                                          _buildCardMetric(
                                            Icons.directions_run_rounded,
                                            'Distance',
                                            '${distanceKm.toStringAsFixed(2)} km',
                                          ),
                                        ],
                                      ),

                                      // Row 3: Action Button (Only shown if workout status is in progress)
                                      if (isInProgress) ...[
                                        const SizedBox(height: 14),
                                        SizedBox(
                                          width: double.infinity,
                                          child: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF2ECC71),
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: _updatingWorkoutId == workoutId
                                                ? null
                                                : () => _completeWorkoutFromHistory(item),
                                            child: _updatingWorkoutId == workoutId
                                                ? const SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                    ),
                                                  )
                                                : FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        const Icon(Icons.check_circle_rounded, size: 18, color: Colors.white),
                                                        const SizedBox(width: 8),
                                                        Text(
                                                          'Complete Workout',
                                                          style: GoogleFonts.poppins(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.bold,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          childCount: filteredList.length,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildSummaryTile({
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
              Icon(icon, color: iconColor, size: 16),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.grey[400],
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                unit,
                style: GoogleFonts.poppins(
                  color: Colors.grey[400],
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCardMetric(IconData icon, String label, String value) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.grey[500]),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: Colors.grey[500],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: const Color(0xFF1E272C),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

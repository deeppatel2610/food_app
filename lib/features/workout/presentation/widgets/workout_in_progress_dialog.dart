import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/repositories/workout_repository.dart';
import '../../data/services/workout_notification_service.dart';
import '../screens/active_workout_screen.dart';

class WorkoutInProgressDialog extends StatefulWidget {
  final Map<String, dynamic> activeWorkout;
  final ScaffoldMessengerState messenger;
  final NavigatorState navigator;

  const WorkoutInProgressDialog({
    super.key,
    required this.activeWorkout,
    required this.messenger,
    required this.navigator,
  });

  @override
  State<WorkoutInProgressDialog> createState() =>
      _WorkoutInProgressDialogState();
}

class _WorkoutInProgressDialogState extends State<WorkoutInProgressDialog> {
  bool _isCompleting = false;

  @override
  Widget build(BuildContext context) {
    final String activeName = widget.activeWorkout['workoutTypeName'] ??
        widget.activeWorkout['workout_type_name'] ??
        'Workout';
    final dynamic rawId = widget.activeWorkout['id'] ??
        widget.activeWorkout['workoutId'] ??
        widget.activeWorkout['workout_id'];
    final int? activeWorkoutId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: const Color(0xFF1E272C),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFF39C12),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Workout In Progress',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You already have an active workout session in progress. Please complete or finish your current workout before starting a new one.',
            style: GoogleFonts.poppins(
              color: Colors.grey[300],
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2C3E50).withOpacity(0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFF39C12).withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF39C12).withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.directions_run_rounded,
                    color: Color(0xFFF39C12),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeName,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Status: In Progress',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFFF39C12),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.end,
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed:
                  _isCompleting ? null : () => Navigator.of(context).pop(),
              child: Text(
                'Dismiss',
                style: GoogleFonts.poppins(color: Colors.grey[400]),
              ),
            ),
            if (activeWorkoutId != null)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF2ECC71)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: _isCompleting
                    ? null
                    : () async {
                        setState(() {
                          _isCompleting = true;
                        });
                        try {
                          await WorkoutRepository.updateWorkoutStatus(
                            workoutId: activeWorkoutId,
                            status: 'completed',
                          );
                          await WorkoutNotificationService
                              .cancelActiveWorkoutNotification();
                          WorkoutNotificationService.activeSession = null;

                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                          widget.messenger.showSnackBar(
                            SnackBar(
                              content: const Row(
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      color: Colors.white, size: 20),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Active workout marked as completed! You can now start a new workout.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              backgroundColor: const Color(0xFF27AE60),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          );
                        } catch (err) {
                          setState(() {
                            _isCompleting = false;
                          });
                          widget.messenger.showSnackBar(
                            SnackBar(
                              content: Text('Failed to complete workout: $err'),
                              backgroundColor: Colors.red[850],
                            ),
                          );
                        }
                      },
                child: _isCompleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                        ),
                      )
                    : Text(
                        'Complete Session',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF2ECC71),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2ECC71),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: _isCompleting
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      widget.navigator.push(
                        MaterialPageRoute(
                          builder: (context) => ActiveWorkoutScreen(
                            workoutData: widget.activeWorkout,
                            isResumed: true,
                          ),
                        ),
                      );
                    },
              child: Text(
                'Resume Active',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

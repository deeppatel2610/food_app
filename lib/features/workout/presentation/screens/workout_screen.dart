import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/dialog_helper.dart';
import '../../data/repositories/workout_repository.dart';
import '../../data/services/workout_notification_service.dart';
import '../widgets/workout_in_progress_dialog.dart';
import 'active_workout_screen.dart';
import 'workout_history_screen.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  List<Map<String, dynamic>> _allWorkouts = [];
  List<Map<String, dynamic>> _filteredWorkouts = [];
  bool _isLoading = true;
  int? _startingWorkoutId;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _failedIconUrls = {};

  @override
  void initState() {
    super.initState();
    _fetchWorkouts();
  }

  Future<void> _fetchWorkouts() async {
    _failedIconUrls.clear();
    setState(() {
      _isLoading = true;
    });

    try {
      final workouts = await WorkoutRepository.getWorkoutTypes();
      setState(() {
        _allWorkouts = workouts;
        _applyFilters();
        _isLoading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _isLoading = false;
      });
      debugPrint('Failed to load workout types: $e');
      if (mounted) {
        if (e is NetworkException) {
          DialogHelper.showNetworkErrorDialog(context, message: e.message);
        } else {
          DialogHelper.showErrorSnackBar(context, e.message);
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      debugPrint('Failed to load workout types: $e');
      if (mounted) {
        if (e is NetworkException ||
            e.toString().contains('SocketException')) {
          DialogHelper.showNetworkErrorDialog(context);
        } else {
          final msg = e.toString().replaceAll('Exception:', '').trim();
          DialogHelper.showErrorSnackBar(
            context,
            msg.isNotEmpty ? msg : 'Failed to load workouts.',
          );
        }
      }
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredWorkouts = _allWorkouts.where((workout) {
        final name = (workout['name'] ?? '').toString().toLowerCase();
        final category = (workout['category'] ?? '').toString().toLowerCase();
        final matchesSearch = name.contains(_searchQuery.toLowerCase()) ||
            category.contains(_searchQuery.toLowerCase());
        final matchesCategory = _selectedCategory == 'All' ||
            workout['category'] == _selectedCategory;
        return matchesSearch && matchesCategory;
      }).toList();
    });
  }

  void _showWorkoutInProgressDialog(Map<String, dynamic> active) {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    showDialog(
      context: context,
      builder: (ctx) => WorkoutInProgressDialog(
        activeWorkout: active,
        messenger: messenger,
        navigator: navigator,
      ),
    );
  }

  Future<void> _startWorkoutSession(Map<String, dynamic> workout) async {
    final dynamic rawId = workout['id'];
    final int? workoutTypeId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');

    if (workoutTypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invalid workout type selected.',
              style: GoogleFonts.poppins()),
          backgroundColor: Colors.red[850],
        ),
      );
      return;
    }

    Map<String, dynamic>? active = WorkoutNotificationService.activeSession;
    if (active == null) {
      try {
        active = await WorkoutRepository.getActiveWorkout();
      } catch (e) {
        debugPrint('Failed to query active workout: $e');
      }
    }

    if (active != null) {
      _showWorkoutInProgressDialog(active);
      return;
    }

    if (!mounted) return;

    final bool hasPermission =
        await PermissionService.handleWorkoutLocationPermission(context);

    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.location_off_rounded,
                    color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Location permission required to track workout.',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            margin: const EdgeInsets.all(16),
            elevation: 8,
            action: SnackBarAction(
              label: 'Grant',
              textColor: const Color(0xFFFDE047),
              onPressed: () {
                _startWorkoutSession(workout);
              },
            ),
          ),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Location permission granted! Starting session...',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.all(16),
          elevation: 8,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    setState(() {
      _startingWorkoutId = workoutTypeId;
    });

    try {
      final sessionData = await WorkoutRepository.startWorkout(workoutTypeId);

      setState(() {
        _startingWorkoutId = null;
      });

      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ActiveWorkoutScreen(
              workoutData: sessionData,
              isResumed: false,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _startingWorkoutId = null;
      });
      debugPrint('Failed to start workout: $e');

      final errStr = e.toString().toLowerCase();
      if (errStr.contains('in progress') ||
          errStr.contains('already have an active')) {
        Map<String, dynamic>? activeSession =
            WorkoutNotificationService.activeSession;
        activeSession ??= await WorkoutRepository.getActiveWorkout();
        if (mounted) {
          _showWorkoutInProgressDialog(
              activeSession ?? {'workoutTypeName': 'Workout'});
        }
        return;
      }

      if (mounted) {
        if (e is ApiException) {
          DialogHelper.showErrorSnackBar(context, e.message);
        } else if (e is NetworkException) {
          DialogHelper.showNetworkErrorDialog(context);
        } else {
          DialogHelper.showErrorSnackBar(
            context,
            'Failed to start workout: $e',
          );
        }
      }
    }
  }

  List<String> get _categories {
    final Set<String> cats = {'All'};
    for (var w in _allWorkouts) {
      if (w['category'] != null && w['category'].toString().isNotEmpty) {
        cats.add(w['category'].toString());
      }
    }
    return cats.toList();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: const Color(0xFF2ECC71),
      backgroundColor: Colors.white,
      onRefresh: _fetchWorkouts,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Fitness & Workouts',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1E272C),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  const WorkoutHistoryScreen(),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.history_rounded,
                                size: 16,
                                color: AppColors.primaryDark,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'History',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select a workout type to explore custom exercises and logs.',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                      _applyFilters();
                    });
                  },
                  style: GoogleFonts.poppins(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search workouts...',
                    hintStyle: GoogleFonts.poppins(
                      color: Colors.grey[400],
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: Color(0xFF27AE60)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded,
                                color: Colors.grey),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _applyFilters();
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          BorderSide(color: Colors.grey[100]!, width: 1.5),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                          color: Colors.grey[150] ?? const Color(0xFFF2F2F2),
                          width: 1.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                          color: Color(0xFF2ECC71), width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14.0),
                  ),
                ),
              ),
            ),
          ),
          if (!_isLoading && _allWorkouts.isNotEmpty)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _categories.length,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20.0, vertical: 8.0),
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: ChoiceChip(
                        label: Text(
                          cat,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isSelected ? Colors.white : Colors.grey[750],
                          ),
                        ),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedCategory = cat;
                              _applyFilters();
                            });
                          }
                        },
                        selectedColor: const Color(0xFF2ECC71),
                        backgroundColor: Colors.white,
                        shadowColor: Colors.black.withOpacity(0.05),
                        elevation: isSelected ? 2 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isSelected
                                ? Colors.transparent
                                : Colors.grey[200]!,
                            width: 1,
                          ),
                        ),
                        showCheckmark: false,
                      ),
                    );
                  },
                ),
              ),
            ),
          if (_isLoading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 100.0),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                  ),
                ),
              ),
            )
          else if (_filteredWorkouts.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 100.0, horizontal: 24.0),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.fitness_center_rounded,
                        size: 64,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _allWorkouts.isEmpty
                            ? 'No workouts found.'
                            : 'No workouts match your filters.',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[600],
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _allWorkouts.isEmpty
                            ? 'Check back later or pull to refresh.'
                            : 'Try updating your search query or category.',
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
              padding: const EdgeInsets.all(24.0),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 16.0,
                  crossAxisSpacing: 16.0,
                  childAspectRatio: 0.85,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final workout = _filteredWorkouts[index];
                    final dynamic rawId = workout['id'];
                    final int? workoutId = rawId is int
                        ? rawId
                        : int.tryParse(rawId?.toString() ?? '');
                    final String name = workout['name'] ?? '';
                    final String category = workout['category'] ?? '';
                    final String iconUrl = workout['iconUrl'] ?? '';
                    final bool isGpsEnabled = workout['isGpsEnabled'] ?? false;
                    final bool isCardStarting = _startingWorkoutId != null &&
                        _startingWorkoutId == workoutId;

                    return TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: Duration(
                          milliseconds: 300 + (index * 50).clamp(0, 200)),
                      curve: Curves.easeOutQuad,
                      builder: (context, value, child) {
                        return Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 15 * (1.0 - value)),
                            child: child,
                          ),
                        );
                      },
                      child: Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isCardStarting
                                ? const Color(0xFF2ECC71)
                                : Colors.grey[200]!,
                            width: isCardStarting ? 2.0 : 1.5,
                          ),
                        ),
                        child: InkWell(
                          onTap: _startingWorkoutId != null
                              ? null
                              : () => _startWorkoutSession(workout),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2ECC71)
                                            .withOpacity(0.08),
                                        shape: BoxShape.circle,
                                      ),
                                      child: isCardStarting
                                          ? const Padding(
                                              padding: EdgeInsets.all(12.0),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                            Color>(
                                                        Color(0xFF2ECC71)),
                                              ),
                                            )
                                          : ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              child: (iconUrl.isNotEmpty &&
                                                      !_failedIconUrls
                                                          .contains(iconUrl))
                                                  ? Image.network(
                                                      iconUrl,
                                                      width: 48,
                                                      height: 48,
                                                      fit: BoxFit.cover,
                                                      headers: iconUrl
                                                              .contains('ngrok')
                                                          ? const {
                                                              'ngrok-skip-browser-warning':
                                                                  'true'
                                                            }
                                                          : null,
                                                      errorBuilder: (context,
                                                          error, stackTrace) {
                                                        if (!_failedIconUrls
                                                            .contains(
                                                                iconUrl)) {
                                                          WidgetsBinding
                                                              .instance
                                                              .addPostFrameCallback(
                                                                  (_) {
                                                            if (mounted &&
                                                                !_failedIconUrls
                                                                    .contains(
                                                                        iconUrl)) {
                                                              setState(() {
                                                                _failedIconUrls
                                                                    .add(
                                                                        iconUrl);
                                                              });
                                                            }
                                                          });
                                                        }
                                                        return const Icon(
                                                          Icons
                                                              .fitness_center_rounded,
                                                          color:
                                                              Color(0xFF27AE60),
                                                          size: 24,
                                                        );
                                                      },
                                                    )
                                                  : const Icon(
                                                      Icons
                                                          .fitness_center_rounded,
                                                      color: Color(0xFF27AE60),
                                                      size: 24,
                                                    ),
                                            ),
                                    ),
                                    if (isGpsEnabled)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.blue[50],
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.location_on_rounded,
                                              size: 11,
                                              color: Colors.blue[700],
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              'GPS',
                                              style: GoogleFonts.poppins(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: const Color(0xFF1E272C),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    category.toUpperCase(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey[500],
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: _filteredWorkouts.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 100),
          ),
        ],
      ),
    );
  }
}

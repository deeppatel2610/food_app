import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../core/utils/dialog_helper.dart';
import '../../../auth/logic/user_provider.dart';
import '../../../food_analysis/data/repositories/food_repository.dart';
import '../../../workout/presentation/screens/workout_history_screen.dart';
import '../../../workout/presentation/screens/workout_screen.dart';
import '../widgets/analyzing_overlay.dart';
import '../widgets/bmi_report_bottom_sheet.dart';
import '../widgets/food_track_item_card.dart';
import '../widgets/home_dashboard_cards.dart';
import '../widgets/home_drawer.dart';
import '../widgets/image_source_picker_sheet.dart';
import '../widgets/scan_action_banner.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  bool _isAnalyzing = false;
  bool _showSlowNetworkWarning = false;
  int _selectedIndex = 0;
  bool _isInit = false;

  late AnimationController _dashboardAnimationController;
  late Animation<double> _calorieProgressAnimation;
  late Animation<double> _calorieCountAnimation;

  final List<Map<String, dynamic>> _scanHistory = [];
  double _consumedCalories = 0.0;
  bool _isLoadingHistory = false;

  @override
  void initState() {
    super.initState();

    _dashboardAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _calorieProgressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _dashboardAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _calorieCountAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _dashboardAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _dashboardAnimationController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      PermissionService.requestNotificationPermission();

      Provider.of<UserProvider>(context, listen: false).refreshUserDetails();
      _loadScanHistory();
      _isInit = true;
    }
  }

  @override
  void dispose() {
    _dashboardAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadScanHistory() async {
    if (mounted) {
      setState(() {
        _isLoadingHistory = true;
      });
    }

    try {
      final todayStr = DateTime.now().toIso8601String().split('T')[0];
      final history = await FoodRepository.getFoodAnalysisHistory(
        isEat: 'true',
        date: todayStr,
      );

      double totalCalories = 0.0;
      for (var item in history) {
        totalCalories += (item['calories'] as num?)?.toDouble() ?? 0.0;
      }

      if (mounted) {
        setState(() {
          _scanHistory.clear();
          _scanHistory.addAll(history);
          _consumedCalories = totalCalories;
          _isLoadingHistory = false;
        });

        _dashboardAnimationController.reset();
        _dashboardAnimationController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingHistory = false;
        });
        final isNetworkError =
            e is NetworkException || e.toString().contains('SocketException');
        if (isNetworkError) {
          DialogHelper.showNetworkErrorDialog(context);
        }
      }
      debugPrint('Failed to load scan history: $e');
    }
  }

  Future<void> _refreshTrackerData() async {
    await Provider.of<UserProvider>(context, listen: false)
        .refreshUserDetails();
    await _loadScanHistory();
  }

  Future<void> _pickAndAnalyzeImage(ImageSource source) async {
    await PermissionService.requestCameraAndPhotosPermission();

    Timer? slowNetworkTimer;
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() {
        _isAnalyzing = true;
        _showSlowNetworkWarning = false;
      });

      slowNetworkTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && _isAnalyzing) {
          setState(() {
            _showSlowNetworkWarning = true;
          });
        }
      });

      final result = await FoodRepository.analyzeFoodImage(image.path);

      slowNetworkTimer.cancel();

      setState(() {
        _isAnalyzing = false;
      });

      if (mounted) {
        final addedResult = await Navigator.pushNamed(
          context,
          RouteNames.foodAnalysis,
          arguments: result,
        );

        if (addedResult != null && addedResult is Map<String, dynamic>) {
          setState(() {
            _scanHistory.insert(0, addedResult);
            final addedCal = addedResult['calories'] is num
                ? (addedResult['calories'] as num).toDouble()
                : double.tryParse(addedResult['calories']?.toString() ?? '') ??
                    0.0;
            _consumedCalories += addedCal;

            _dashboardAnimationController.reset();
            _dashboardAnimationController.forward();
          });
        }
      }
    } on ValidationException catch (e) {
      slowNetworkTimer?.cancel();
      setState(() {
        _isAnalyzing = false;
      });
      if (mounted) {
        _showFormattedErrorDialog(
          'Scan Warning',
          e.message,
          Icons.no_food_rounded,
          const Color(0xFFE67E22),
        );
      }
    } on ApiException catch (e) {
      slowNetworkTimer?.cancel();
      setState(() {
        _isAnalyzing = false;
      });
      if (mounted) {
        if (e is NetworkException) {
          DialogHelper.showNetworkErrorDialog(context, message: e.message);
        } else {
          DialogHelper.showErrorSnackBar(context, e.message);
        }
      }
    } catch (e) {
      slowNetworkTimer?.cancel();
      setState(() {
        _isAnalyzing = false;
      });
      if (mounted) {
        final isNetworkError =
            e is NetworkException || e.toString().contains('SocketException');
        if (isNetworkError) {
          DialogHelper.showNetworkErrorDialog(context);
        } else {
          final msg = e is ApiException
              ? e.message
              : e.toString().replaceAll('Exception:', '').trim();
          DialogHelper.showErrorSnackBar(
            context,
            msg.isNotEmpty
                ? msg
                : 'Failed to analyze image. Please try again.',
          );
        }
      }
    }
  }

  void _showFormattedErrorDialog(
      String title, String message, IconData icon, Color color) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24.0),
          ),
          icon: Icon(icon, color: color, size: 48),
          title: Text(
            title,
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: const Color(0xFF1E272C),
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[600],
              height: 1.5,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2ECC71),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Dismiss',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      builder: (BuildContext context) {
        return ImageSourcePickerSheet(
          onSelectSource: _pickAndAnalyzeImage,
        );
      },
    );
  }

  void _showBMIReportBottomSheet(double bmi, String category, String report) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return BmiReportBottomSheet(
          bmi: bmi,
          category: category,
          report: report,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final user = userProvider.user;

    final String firstName = user?.firstName ?? 'Guest';
    final double bmi = user?.bmi ?? 0.0;
    final String bmiCategory = user?.bmiCategory ?? 'Normal';
    final String bmiReport = user?.bmiReport ??
        'BMI report and recommendations are provided by the backend API.';
    final double dailyCalorieTarget = userProvider.calorieTarget;
    final caloriePercent =
        (_consumedCalories / dailyCalorieTarget).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FBF9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1E272C)),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded, size: 28),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(
          _selectedIndex == 0 ? 'Dashboard' : 'Workouts',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: const Color(0xFF1E272C),
          ),
        ),
        centerTitle: true,
      ),
      drawer: HomeDrawer(
        firstName: firstName,
        lastName: user?.lastName ?? '',
        email: user?.email ?? '',
        selectedIndex: _selectedIndex,
        onSelectTab: (index) {
          setState(() {
            _selectedIndex = index;
          });
          Navigator.pop(context);
        },
        onOpenWorkoutHistory: () {
          Navigator.pop(context);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const WorkoutHistoryScreen(),
            ),
          );
        },
        onOpenAiReport: () {
          Navigator.pop(context);
          Navigator.pushNamed(context, RouteNames.aiBmiReport);
        },
        onLogout: () async {
          final provider = Provider.of<UserProvider>(context, listen: false);
          await provider.logout();
          if (!context.mounted) return;
          Navigator.pushNamedAndRemoveUntil(
            context,
            RouteNames.welcome,
            (route) => false,
          );
        },
      ),
      body: Stack(
        children: [
          SafeArea(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                RefreshIndicator(
                  color: const Color(0xFF2ECC71),
                  backgroundColor: Colors.white,
                  onRefresh: _refreshTrackerData,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Hello, $firstName! 👋',
                                    style: GoogleFonts.outfit(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF1E272C),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Let\'s reach your health goals today.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                              GestureDetector(
                                onTap: () {
                                  Navigator.pushNamed(
                                      context, RouteNames.profile);
                                },
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFF2ECC71)
                                        .withOpacity(0.1),
                                    border: Border.all(
                                        color: const Color(0xFF2ECC71),
                                        width: 1.5),
                                  ),
                                  child: const Icon(Icons.person,
                                      color: Color(0xFF27AE60), size: 24),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: HomeCalorieBmiCards(
                          dashboardAnimationController:
                              _dashboardAnimationController,
                          calorieProgressAnimation: _calorieProgressAnimation,
                          calorieCountAnimation: _calorieCountAnimation,
                          caloriePercent: caloriePercent,
                          consumedCalories: _consumedCalories,
                          dailyCalorieTarget: dailyCalorieTarget,
                          bmi: bmi,
                          bmiCategory: bmiCategory,
                          onBmiTap: () => _showBMIReportBottomSheet(
                              bmi, bmiCategory, bmiReport),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: ScanActionBanner(
                          onScanTap: _showImageSourcePicker,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24.0, vertical: 8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Today\'s Food Track',
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E272C),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pushNamed(
                                      context, RouteNames.allScans);
                                },
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      'See All Scans',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF27AE60),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 10,
                                      color: Color(0xFF27AE60),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _isLoadingHistory
                          ? const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 40.0),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFF2ECC71),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : _scanHistory.isEmpty
                              ? SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 40.0),
                                    child: Center(
                                      child: Column(
                                        children: [
                                          const Icon(Icons.restaurant_rounded,
                                              size: 48, color: Colors.grey),
                                          const SizedBox(height: 12),
                                          Text(
                                            'No food items scanned today.',
                                            style: GoogleFonts.poppins(
                                                fontSize: 13,
                                                color: Colors.grey[400]),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              : SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final item = _scanHistory[index];
                                      return FoodTrackItemCard(
                                        item: item,
                                        index: index,
                                        onTap: () {
                                          final Map<String, dynamic> argMap =
                                              Map<String, dynamic>.from(item);
                                          argMap['isFromHistory'] = true;
                                          Navigator.pushNamed(
                                            context,
                                            RouteNames.foodAnalysis,
                                            arguments: argMap,
                                          );
                                        },
                                      );
                                    },
                                    childCount: _scanHistory.length,
                                  ),
                                ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 80),
                      ),
                    ],
                  ),
                ),
                const WorkoutScreen(),
              ],
            ),
          ),
          if (_isAnalyzing)
            AnalyzingOverlay(showSlowNetworkWarning: _showSlowNetworkWarning),
        ],
      ),
    );
  }
}

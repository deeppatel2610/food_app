import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../services/permission_service.dart';
import '../utils/dialog_helper.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import 'workout_screen.dart';
import 'workout_history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  bool _isAnalyzing = false;
  bool _showSlowNetworkWarning = false;
  int _selectedIndex = 0; // 0 = Tracker Tab, 1 = Workouts Tab
  bool _isInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      // 1st Rule: Request Local Notification Permission when landing on Home Screen
      PermissionService.requestNotificationPermission();

      Provider.of<UserProvider>(context, listen: false).refreshUserDetails();
      _loadScanHistory();
      _isInit = true;
    }
  }

  Future<void> _loadScanHistory() async {
    if (mounted) {
      setState(() {
        _isLoadingHistory = true;
      });
    }

    try {
      final todayStr = DateTime.now().toIso8601String().split('T')[0];
      final history = await ApiService.getFoodAnalysisHistory(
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

        // Re-trigger progress count animation
        _dashboardAnimationController.reset();
        _dashboardAnimationController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingHistory = false;
        });
        final isNetworkError = e.toString().contains('NetworkException') ||
            e.toString().contains('SocketException');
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

  // Dashboard animation variables
  late AnimationController _dashboardAnimationController;
  late Animation<double> _calorieProgressAnimation;
  late Animation<double> _calorieCountAnimation;

  // Scanned food history state
  final List<Map<String, dynamic>> _scanHistory = [];
  double _consumedCalories = 0.0;
  bool _isLoadingHistory = false;

  @override
  void initState() {
    super.initState();

    // Initial dashboard animations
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
  void dispose() {
    _dashboardAnimationController.dispose();
    super.dispose();
  }

  // Handle picking an image from camera or library
  Future<void> _pickAndAnalyzeImage(ImageSource source) async {
    // 2nd Rule: Request Camera & Photos permission when photo/save/scan button is pressed
    await PermissionService.requestCameraAndPhotosPermission();

    Timer? slowNetworkTimer;
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image == null) return; // User cancelled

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

      // Send image to our backend ApiService
      final result = await ApiService.analyzeFoodImage(image.path);

      slowNetworkTimer.cancel();

      setState(() {
        _isAnalyzing = false;
      });

      // Navigate to Food Analysis Screen and await returned result
      if (mounted) {
        final addedResult = await Navigator.pushNamed(
          context,
          '/food_analysis',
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

            // Re-trigger progress count animation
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.message, style: GoogleFonts.poppins()),
              backgroundColor: Colors.red[800],
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      slowNetworkTimer?.cancel();
      setState(() {
        _isAnalyzing = false;
      });
      if (mounted) {
        final isNetworkError = e.toString().contains('NetworkException') ||
            e.toString().contains('SocketException');
        if (isNetworkError) {
          DialogHelper.showNetworkErrorDialog(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to analyze image. Please try again.',
                  style: GoogleFonts.poppins()),
              backgroundColor: Colors.red[800],
              behavior: SnackBarBehavior.floating,
            ),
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

  // Opens camera or library selection bottom sheet
  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(vertical: 20.0, horizontal: 24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scan Meal Nutrition',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E272C),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Capture or pick an image of your food to identify calories, ingredients, and get health metrics.',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[500],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildPickerOption(
                      icon: Icons.camera_alt_rounded,
                      label: 'Camera',
                      color: const Color(0xFF2ECC71),
                      onTap: () {
                        Navigator.pop(context);
                        _pickAndAnalyzeImage(ImageSource.camera);
                      },
                    ),
                    _buildPickerOption(
                      icon: Icons.photo_library_rounded,
                      label: 'Gallery',
                      color: const Color(0xFFE67E22),
                      onTap: () {
                        Navigator.pop(context);
                        _pickAndAnalyzeImage(ImageSource.gallery);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPickerOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 110,
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.2), width: 1.5),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 36),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Opens bottom sheet with full BMI recommendations directly from backend
  void _showBMIReportBottomSheet(double bmi, String category, String report) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.8,
          minChildSize: 0.3,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your BMI Report',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E272C),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2ECC71).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          category,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF27AE60),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // BMI Value Circle Visual
                  Center(
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(
                            color: const Color(0xFF2ECC71), width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2ECC71).withOpacity(0.15),
                            blurRadius: 15,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              bmi.toStringAsFixed(1),
                              style: GoogleFonts.outfit(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1E272C),
                              ),
                            ),
                            Text(
                              'BMI',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                  Text(
                    'NutriLife Clinical Advice',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    report,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey[600],
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/ai_bmi_report');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF27AE60),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(
                        'View Full Gemini AI Analysis',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final user = userProvider.user;

    final String firstName = user?.firstName ?? 'Guest';

    // Dynamic Health Calculations (BMI, Category, Report & Calorie Budget supplied directly by backend)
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
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF2ECC71), Color(0xFF27AE60)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Text(
                  firstName.isNotEmpty ? firstName[0] : 'G',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF27AE60),
                    fontWeight: FontWeight.bold,
                    fontSize: 28,
                  ),
                ),
              ),
              accountName: Text(
                '$firstName ${user?.lastName ?? ''}'.trim(),
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 16,
                ),
              ),
              accountEmail: Text(
                user?.email ?? '',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.space_dashboard_rounded,
                color: _selectedIndex == 0
                    ? const Color(0xFF27AE60)
                    : Colors.grey[600],
              ),
              title: Text(
                'Dashboard',
                style: GoogleFonts.poppins(
                  fontWeight:
                      _selectedIndex == 0 ? FontWeight.bold : FontWeight.normal,
                  color: _selectedIndex == 0
                      ? const Color(0xFF27AE60)
                      : const Color(0xFF1E272C),
                ),
              ),
              selected: _selectedIndex == 0,
              onTap: () {
                setState(() {
                  _selectedIndex = 0;
                });
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.fitness_center_rounded,
                color: _selectedIndex == 1
                    ? const Color(0xFF27AE60)
                    : Colors.grey[600],
              ),
              title: Text(
                'Workouts',
                style: GoogleFonts.poppins(
                  fontWeight:
                      _selectedIndex == 1 ? FontWeight.bold : FontWeight.normal,
                  color: _selectedIndex == 1
                      ? const Color(0xFF27AE60)
                      : const Color(0xFF1E272C),
                ),
              ),
              selected: _selectedIndex == 1,
              onTap: () {
                setState(() {
                  _selectedIndex = 1;
                });
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.history_rounded,
                color: Colors.grey[600],
              ),
              title: Text(
                'Workout History',
                style: GoogleFonts.poppins(
                  color: const Color(0xFF1E272C),
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const WorkoutHistoryScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF27AE60),
              ),
              title: Row(
                children: [
                  Text(
                    'AI Health Report',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF1E272C),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF27AE60).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'AI',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF27AE60),
                      ),
                    ),
                  ),
                ],
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/ai_bmi_report');
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading:
                  const Icon(Icons.logout_rounded, color: Colors.redAccent),
              title: Text(
                'Logout',
                style: GoogleFonts.poppins(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () async {
                final userProvider =
                    Provider.of<UserProvider>(context, listen: false);
                await userProvider.logout();
                if (!context.mounted) return;
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/welcome',
                  (route) => false,
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      body: Stack(
        children: [
          SafeArea(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                // Tab 0: Dynamic Daily Calorie & BMI Tracker dashboard
                RefreshIndicator(
                  color: const Color(0xFF2ECC71),
                  backgroundColor: Colors.white,
                  onRefresh: _refreshTrackerData,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      // A. Top bar Profile Section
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
                              // Circular avatar wrapping ProfileScreen routing
                              GestureDetector(
                                onTap: () {
                                  Navigator.pushNamed(context, '/profile');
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

                      // B. Calorie Budget & BMI Cards
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Card(
                                  elevation: 0,
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: BorderSide(
                                        color: Colors.grey[150]
                                            .colorWithBorderDefault(),
                                        width: 1.5),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      children: [
                                        Text(
                                          'Daily Calories',
                                          style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        AnimatedBuilder(
                                          animation:
                                              _dashboardAnimationController,
                                          builder: (context, child) {
                                            final currentPercent =
                                                caloriePercent *
                                                    _calorieProgressAnimation
                                                        .value;
                                            final animatedCalories =
                                                (_consumedCalories *
                                                        _calorieCountAnimation
                                                            .value)
                                                    .toInt();
                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                SizedBox(
                                                  width: 80,
                                                  height: 80,
                                                  child:
                                                      CircularProgressIndicator(
                                                    value: currentPercent,
                                                    strokeWidth: 7,
                                                    backgroundColor:
                                                        Colors.grey[100],
                                                    valueColor:
                                                        const AlwaysStoppedAnimation<
                                                                Color>(
                                                            Color(0xFF2ECC71)),
                                                  ),
                                                ),
                                                Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      animatedCalories
                                                          .toString(),
                                                      style: GoogleFonts.outfit(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: const Color(
                                                            0xFF1E272C),
                                                      ),
                                                    ),
                                                    Text(
                                                      '/${dailyCalorieTarget.toInt()}',
                                                      style:
                                                          GoogleFonts.poppins(
                                                        fontSize: 10,
                                                        color: Colors.grey[500],
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Budget Target',
                                          style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: Colors.grey[400]),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: InkWell(
                                  onTap: () => _showBMIReportBottomSheet(
                                      bmi, bmiCategory, bmiReport),
                                  child: Card(
                                    elevation: 0,
                                    color: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide(
                                          color: Colors.grey[150]
                                              .colorWithBorderDefault(),
                                          width: 1.5),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Column(
                                        children: [
                                          Text(
                                            'BMI Status',
                                            style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Container(
                                            width: 70,
                                            height: 70,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: const Color(0xFF2ECC71)
                                                  .withOpacity(0.08),
                                            ),
                                            child: Center(
                                              child: Text(
                                                bmi.toStringAsFixed(1),
                                                style: GoogleFonts.outfit(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      const Color(0xFF27AE60),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                          Text(
                                            bmiCategory,
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: const Color(0xFF1E272C),
                                            ),
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.auto_awesome_rounded,
                                                size: 10,
                                                color: Color(0xFF27AE60),
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                'AI Health Report',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 10,
                                                  color:
                                                      const Color(0xFF27AE60),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // C. Central Scan Action Bar
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24.0, vertical: 20.0),
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF2ECC71), Color(0xFF27AE60)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFF27AE60).withOpacity(0.2),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Ready to Track?',
                                        style: GoogleFonts.outfit(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Take a photo of your food to instantly analyze calories & health impact.',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.white.withOpacity(0.85),
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                ElevatedButton(
                                  onPressed: _showImageSourcePicker,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF27AE60),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.photo_camera_rounded,
                                          size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Scan',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // D. Scan History Header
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
                                  Navigator.pushNamed(context, '/all_scans');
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

                      // E. History List Items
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
                                      final status = item['status'] as String;

                                      final statusColor = status == 'Healthy'
                                          ? const Color(0xFF2ECC71)
                                          : status == 'Avoid'
                                              ? const Color(0xFFE74C3C)
                                              : const Color(0xFFE67E22);

                                      return TweenAnimationBuilder<double>(
                                        tween:
                                            Tween<double>(begin: 0.0, end: 1.0),
                                        duration: Duration(
                                            milliseconds: 350 +
                                                (index * 80).clamp(0, 300)),
                                        curve: Curves.easeOutQuad,
                                        builder: (context, value, child) {
                                          return Opacity(
                                            opacity: value,
                                            child: Transform.translate(
                                              offset:
                                                  Offset(0, 15 * (1.0 - value)),
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 24.0, vertical: 8.0),
                                          child: Card(
                                            elevation: 0,
                                            color: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              side: BorderSide(
                                                  color: Colors.grey[100]!,
                                                  width: 1),
                                            ),
                                            child: ListTile(
                                              contentPadding:
                                                  const EdgeInsets.all(12),
                                              leading: Container(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: statusColor
                                                      .withOpacity(0.08),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  status == 'Healthy'
                                                      ? Icons.spa_rounded
                                                      : status == 'Avoid'
                                                          ? Icons
                                                              .fastfood_rounded
                                                          : Icons
                                                              .cookie_rounded,
                                                  color: statusColor,
                                                  size: 24,
                                                ),
                                              ),
                                              title: Text(
                                                item['name'],
                                                style: GoogleFonts.poppins(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(0xFF1E272C),
                                                ),
                                              ),
                                              subtitle: Text(
                                                '${item['calories']} kcal | ${status.toUpperCase()}',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: statusColor,
                                                ),
                                              ),
                                              trailing: const Icon(
                                                  Icons
                                                      .arrow_forward_ios_rounded,
                                                  size: 14,
                                                  color: Colors.grey),
                                              onTap: () {
                                                // Pass isFromHistory to hide bottom button in details
                                                final Map<String, dynamic>
                                                    argMap =
                                                    Map<String, dynamic>.from(
                                                        item);
                                                argMap['isFromHistory'] = true;
                                                Navigator.pushNamed(
                                                    context, '/food_analysis',
                                                    arguments: argMap);
                                              },
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    childCount: _scanHistory.length,
                                  ),
                                ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 80),
                      )
                    ],
                  ),
                ),

                // Tab 1: Workouts
                const WorkoutScreen(),
              ],
            ),
          ),

          // loader for API scan request
          if (_isAnalyzing)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: Center(
                child: Card(
                  elevation: 5,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(
                            strokeWidth: 4,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF2ECC71)),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'NutriLife Image AI',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Analyzing ingredients & nutrition...',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                        if (_showSlowNetworkWarning) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF9E7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFFF39C12), width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.wifi_off_rounded,
                                  color: Color(0xFFD35400),
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Slow connection detected. Please wait...',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF7E5109),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

extension GreyTextDefaultBorderExtension on Color? {
  Color colorWithBorderDefault() {
    return const Color(0xFFF2F2F2);
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/ai_bmi_report.dart';
import '../../data/repositories/profile_repository.dart';
import '../widgets/ai_bmi_report_cards.dart';

class AiBmiReportScreen extends StatefulWidget {
  const AiBmiReportScreen({super.key});

  @override
  State<AiBmiReportScreen> createState() => _AiBmiReportScreenState();
}

class _AiBmiReportScreenState extends State<AiBmiReportScreen>
    with SingleTickerProviderStateMixin {
  late Future<AiBmiReport> _reportFuture;
  bool _isRefreshing = false;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _loadReport(refresh: false);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _loadReport({bool refresh = false}) {
    setState(() {
      if (refresh) {
        _isRefreshing = true;
      }
      _reportFuture = ProfileRepository.getAiBmiReport(refresh: refresh)
          .then((data) {
        _fadeController.forward(from: 0.0);
        if (mounted) {
          setState(() {
            _isRefreshing = false;
          });
        }
        return data;
      }).catchError((err) {
        if (mounted) {
          setState(() {
            _isRefreshing = false;
          });
        }
        throw err;
      });
    });
  }

  Color _getCategoryColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('underweight')) {
      return const Color(0xFF3B82F6);
    } else if (lower.contains('normal') || lower.contains('healthy')) {
      return const Color(0xFF27AE60);
    } else if (lower.contains('overweight')) {
      return const Color(0xFFE67E22);
    } else if (lower.contains('obese')) {
      return const Color(0xFFE74C3C);
    }
    return const Color(0xFF27AE60);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Color(0xFF1E272C)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF27AE60),
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'AI BMI Health Report',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: const Color(0xFF1E272C),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Color(0xFF27AE60)),
                    ),
                  )
                : const Icon(Icons.refresh_rounded, color: Color(0xFF27AE60)),
            tooltip: 'Regenerate with AI',
            onPressed: _isRefreshing ? null : () => _loadReport(refresh: true),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isRefreshing ? null : () => _loadReport(refresh: true),
        backgroundColor: const Color(0xFF27AE60),
        foregroundColor: Colors.white,
        elevation: 3,
        icon: _isRefreshing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Icon(Icons.auto_awesome_rounded, size: 20),
        label: Text(
          _isRefreshing ? 'Consulting Gemini...' : 'Regenerate with AI',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
      body: FutureBuilder<AiBmiReport>(
        future: _reportFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting ||
              _isRefreshing) {
            return const AiBmiLoadingState();
          }

          if (snapshot.hasError) {
            return AiBmiErrorState(
              message: snapshot.error.toString(),
              onRetry: () => _loadReport(refresh: true),
            );
          }

          if (!snapshot.hasData) {
            return AiBmiErrorState(
              message: 'No report data received.',
              onRetry: () => _loadReport(refresh: true),
            );
          }

          final report = snapshot.data!;
          return FadeTransition(
            opacity: _fadeAnimation,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AiBmiHeaderCard(
                    report: report,
                    categoryColor: _getCategoryColor(report.bmiCategory),
                  ),
                  const SizedBox(height: 20),
                  AiBmiHealthSummaryCard(report: report),
                  const SizedBox(height: 20),
                  AiBmiNutritionDietCard(report: report),
                  const SizedBox(height: 20),
                  AiBmiWorkoutPlanCard(report: report),
                  const SizedBox(height: 20),
                  AiBmiLifestyleAndMotivationCard(report: report),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

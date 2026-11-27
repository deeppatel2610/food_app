import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/services/server_health_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../widgets/server_health_status_card.dart';

class ServerHealthScreen extends StatefulWidget {
  final bool isLoggedIn;
  final Map<String, dynamic>? savedUser;
  final StartupHealthCheckRunner? healthCheckRunner;

  const ServerHealthScreen({
    super.key,
    required this.isLoggedIn,
    this.savedUser,
    this.healthCheckRunner,
  });

  @override
  State<ServerHealthScreen> createState() => _ServerHealthScreenState();
}

class _ServerHealthScreenState extends State<ServerHealthScreen> {
  bool _isChecking = true;
  int _attempt = 1;
  int _elapsedSeconds = 0;
  String _title = AppStrings.serverCheckTitle;
  String _message = AppStrings.serverCheckingMessage;
  Timer? _elapsedTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startHealthCheck();
      }
    });
  }

  @override
  void dispose() {
    _stopElapsedTimer();
    super.dispose();
  }

  void _startElapsedTimer() {
    _stopElapsedTimer();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isChecking) {
        _stopElapsedTimer();
        return;
      }
      setState(() {
        _elapsedSeconds += 1;
        if (_elapsedSeconds >= 4 && _message == AppStrings.serverCheckingMessage) {
          _message = AppStrings.serverWakingMessage;
        }
      });
    });
  }

  void _stopElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  Future<void> _startHealthCheck() async {
    setState(() {
      _isChecking = true;
      _attempt = 1;
      _elapsedSeconds = 0;
      _title = AppStrings.serverCheckTitle;
      _message = AppStrings.serverCheckingMessage;
    });
    _startElapsedTimer();

    final runner =
        widget.healthCheckRunner ?? ServerHealthService.ensureServerHealthy;

    final result = await runner(
      onProgress: (progress) {
        if (!mounted) return;
        setState(() {
          _attempt = progress.attempt;
          if (progress.state == ServerHealthState.wakingUp) {
            _message = progress.message;
          } else if (progress.state == ServerHealthState.checking &&
              _elapsedSeconds < 4) {
            _message = progress.message;
          }
        });
      },
    );

    _stopElapsedTimer();
    if (!mounted) return;

    if (result.isHealthy) {
      final targetRoute =
          widget.isLoggedIn ? RouteNames.home : RouteNames.welcome;
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (route) => false,
        arguments: widget.isLoggedIn ? widget.savedUser : null,
      );
      return;
    }

    setState(() {
      _isChecking = false;
      _attempt = result.attempts;
      _title = AppStrings.serverUnreachableTitle;
      _message = result.message.isNotEmpty
          ? result.message
          : AppStrings.serverUnreachableMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE0F2FE),
              Color(0xFFD1FAE5),
              AppColors.background,
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: AppGradients.primaryGradient,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.28),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.eco_rounded,
                        size: 40,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.appName,
                      style: GoogleFonts.outfit(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 28),
                    ServerHealthStatusCard(
                      isChecking: _isChecking,
                      title: _title,
                      message: _message,
                      attempt: _attempt,
                      elapsedSeconds: _elapsedSeconds,
                      onRetry: _startHealthCheck,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

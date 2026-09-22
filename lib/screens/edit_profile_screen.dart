import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import '../services/profile_service.dart';
import '../utils/shared_preferences_key.dart';
import '../widgets/custom_text_field.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final ProfileService _profileService = ProfileService();

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _usernameController;
  late TextEditingController _emailController;
  late TextEditingController _ageController;
  late TextEditingController _weightController;
  late TextEditingController _heightController;
  late TextEditingController _conditionsController;

  String _selectedBloodGroup = 'O+';
  bool _isLoading = false;
  bool _isInit = false;

  final List<String> _bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      final user = Provider.of<UserProvider>(context).user;

      _firstNameController = TextEditingController(text: user?.firstName ?? '');
      _lastNameController = TextEditingController(text: user?.lastName ?? '');
      _usernameController = TextEditingController(text: user?.username ?? '');
      _emailController = TextEditingController(text: user?.email ?? '');
      _ageController = TextEditingController(text: user != null ? user.age.toString() : '');
      _weightController = TextEditingController(text: user != null ? user.weight.toStringAsFixed(1) : '');
      _heightController = TextEditingController(text: user != null ? user.height.toStringAsFixed(0) : '');

      final conditions = user?.healthConditions ?? [];
      _conditionsController = TextEditingController(
        text: (conditions.isEmpty || conditions.first == 'None')
            ? ''
            : conditions.join(', '),
      );

      final String bg = user?.bloodGroup ?? user?['blood_group']?.toString() ?? 'O+';
      if (_bloodGroups.contains(bg)) {
        _selectedBloodGroup = bg;
      }

      _isInit = true;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _conditionsController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildUpdatePayload() {
    final healthProblem = _conditionsController.text.trim().isEmpty
        ? 'None'
        : _conditionsController.text.trim();

    return {
      'first_name': _firstNameController.text.trim(),
      'last_name': _lastNameController.text.trim(),
      'username': _usernameController.text.trim(),
      'email': _emailController.text.trim(),
      'age': int.tryParse(_ageController.text.trim()) ?? 25,
      'weight': double.tryParse(_weightController.text.trim()) ?? 70.0,
      'height': double.tryParse(_heightController.text.trim()) ?? 175.0,
      'blood_group': _selectedBloodGroup,
      'health_problem': healthProblem,
    };
  }

  void _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    // Dismiss keyboard
    FocusScope.of(context).unfocus();

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _isLoading = true);

    try {
      final userToken = await ApiService.getStoredToken() ?? '';
      final updateData = _buildUpdatePayload();

      final result = await _profileService.requestProfileUpdate(
        token: userToken,
        updateData: updateData,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      final data = result['data'] is Map<String, dynamic>
          ? result['data'] as Map<String, dynamic>
          : <String, dynamic>{};

      final bool requiresOtp = data['requiresOtp'] == true ||
          result['requiresOtp'] == true;

      if (requiresOtp) {
        final bool isEmailChange = data['isEmailChange'] == true ||
            result['isEmailChange'] == true;

        final currentLoggedInEmail = userProvider.user?.email ?? '';
        final oldEmail = data['oldEmail']?.toString() ??
            data['email']?.toString() ??
            (currentLoggedInEmail.isNotEmpty ? currentLoggedInEmail : _emailController.text.trim());
        final newEmail = data['newEmail']?.toString() ??
            _emailController.text.trim();

        _showOtpBottomSheet(
          isEmailChange: isEmailChange,
          oldEmail: oldEmail,
          newEmail: newEmail,
        );
      } else {
        // Direct update completed (in case backend applied changes directly)
        final rawUser = data.isNotEmpty ? data : (result['user'] ?? result);
        if (rawUser is Map<String, dynamic>) {
          final updatedUser = UserModel.fromJson(rawUser);
          userProvider.setUser(updatedUser);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(userDataKey, jsonEncode(updatedUser.toJson()));
        }

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'Profile updated successfully!',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: const Color(0xFF27AE60),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        navigator.pop(true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins()),
          backgroundColor: Colors.red[800],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Failed to request update: ${e.toString().replaceAll("Exception:", "").trim()}',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: Colors.red[800],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _showOtpBottomSheet({
    required bool isEmailChange,
    required String oldEmail,
    String? newEmail,
  }) {
    final singleOtpController = TextEditingController();
    final oldOtpController = TextEditingController();
    final newOtpController = TextEditingController();

    final singleOtpFocusNode = FocusNode();
    final oldOtpFocusNode = FocusNode();
    final newOtpFocusNode = FocusNode();

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final rootMessenger = ScaffoldMessenger.of(context);
    final rootNavigator = Navigator.of(context);

    bool isVerifyingOtp = false;
    bool isResendingOtp = false;
    String? otpError;

    final Color themeColor = isEmailChange ? const Color(0xFFE67E22) : const Color(0xFF2ECC71);
    final Color buttonColor = isEmailChange ? const Color(0xFFD35400) : const Color(0xFF27AE60);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top drag handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Header Icon
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: themeColor.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isEmailChange ? Icons.security_rounded : Icons.mark_email_read_outlined,
                        size: 36,
                        color: themeColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Title
                  Text(
                    isEmailChange
                        ? 'Dual Email Verification Required'
                        : 'Verify Profile Update',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Subtitle description
                  Text(
                    isEmailChange
                        ? 'To change your email, enter both codes sent to:\n1) $oldEmail\n2) ${newEmail ?? ''}'
                        : 'Enter the 6-digit code sent to\n$oldEmail',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey[600],
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Input fields: Dual OTP or Single OTP
                  if (isEmailChange) ...[
                    // Old Email OTP Field
                    Text(
                      'Current Email Code ($oldEmail)',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E272C),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: oldOtpController,
                      focusNode: oldOtpFocusNode,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        letterSpacing: 8,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E272C),
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '------',
                        hintStyle: GoogleFonts.poppins(letterSpacing: 8, color: Colors.grey[400]),
                        filled: true,
                        fillColor: const Color(0xFFF9FAF9),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey[300]!, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: themeColor, width: 2),
                        ),
                      ),
                      onChanged: (_) {
                        if (otpError != null) setSheetState(() => otpError = null);
                      },
                    ),

                    const SizedBox(height: 14),

                    // New Email OTP Field
                    Text(
                      'New Email Code (${newEmail ?? ''})',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E272C),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: newOtpController,
                      focusNode: newOtpFocusNode,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        letterSpacing: 8,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E272C),
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '------',
                        hintStyle: GoogleFonts.poppins(letterSpacing: 8, color: Colors.grey[400]),
                        filled: true,
                        fillColor: const Color(0xFFF9FAF9),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey[300]!, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: themeColor, width: 2),
                        ),
                      ),
                      onChanged: (_) {
                        if (otpError != null) setSheetState(() => otpError = null);
                      },
                    ),
                  ] else ...[
                    // Single OTP Field
                    TextField(
                      controller: singleOtpController,
                      focusNode: singleOtpFocusNode,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: GoogleFonts.poppins(
                        fontSize: 26,
                        letterSpacing: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E272C),
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '------',
                        hintStyle: GoogleFonts.poppins(
                          letterSpacing: 10,
                          color: Colors.grey[400],
                          fontWeight: FontWeight.bold,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF6F8F6),
                        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey[300]!, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: themeColor, width: 2),
                        ),
                      ),
                      onChanged: (_) {
                        if (otpError != null) setSheetState(() => otpError = null);
                      },
                    ),
                  ],

                  // Inline error alert
                  if (otpError != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 16, color: Colors.red),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            otpError!,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.red[700],
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Verify Button
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: buttonColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: isVerifyingOtp
                          ? null
                          : () async {
                              Map<String, dynamic> verifyPayload;

                              if (isEmailChange) {
                                final oldOtp = oldOtpController.text.trim();
                                final newOtp = newOtpController.text.trim();
                                if (oldOtp.length < 6 || newOtp.length < 6) {
                                  setSheetState(() {
                                    otpError = 'Please enter both 6-digit OTP codes.';
                                  });
                                  return;
                                }
                                verifyPayload = {
                                  'old_email_otp': oldOtp,
                                  'new_email_otp': newOtp,
                                };
                              } else {
                                final otp = singleOtpController.text.trim();
                                if (otp.length < 6) {
                                  setSheetState(() {
                                    otpError = 'Please enter the 6-digit OTP code.';
                                  });
                                  return;
                                }
                                verifyPayload = {'otp': otp};
                              }

                              setSheetState(() {
                                isVerifyingOtp = true;
                                otpError = null;
                              });

                              try {
                                final userToken = await ApiService.getStoredToken() ?? '';
                                final verifyResult = await _profileService.verifyProfileUpdateOtp(
                                  token: userToken,
                                  payload: verifyPayload,
                                );

                                // Save & update Provider
                                final rawUser = (verifyResult['data'] is Map<String, dynamic>)
                                    ? verifyResult['data'] as Map<String, dynamic>
                                    : (verifyResult['user'] is Map<String, dynamic>
                                        ? verifyResult['user'] as Map<String, dynamic>
                                        : verifyResult);

                                final updatedUser = UserModel.fromJson(rawUser);

                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setString(userDataKey, jsonEncode(updatedUser.toJson()));

                                userProvider.setUser(updatedUser);

                                if (ctx.mounted) {
                                  Navigator.pop(ctx); // Close sheet
                                }

                                rootMessenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      verifyResult['message'] ?? 'Profile updated successfully!',
                                      style: GoogleFonts.poppins(),
                                    ),
                                    backgroundColor: const Color(0xFF27AE60),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                );
                                rootNavigator.pop(true); // Return to profile
                              } on ApiException catch (err) {
                                setSheetState(() {
                                  isVerifyingOtp = false;
                                  otpError = err.message;
                                });
                              } catch (err) {
                                setSheetState(() {
                                  isVerifyingOtp = false;
                                  otpError = 'Invalid or expired OTP. Please try again.';
                                });
                              }
                            },
                      child: isVerifyingOtp
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              isEmailChange ? 'Verify & Save Changes' : 'Confirm & Update Profile',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Resend Code Option
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Didn't receive the code? ",
                        style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600]),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: isResendingOtp || isVerifyingOtp
                            ? null
                            : () async {
                                setSheetState(() {
                                  isResendingOtp = true;
                                  otpError = null;
                                });
                                try {
                                  final userToken = await ApiService.getStoredToken() ?? '';
                                  final updateData = _buildUpdatePayload();
                                  await _profileService.requestProfileUpdate(
                                    token: userToken,
                                    updateData: updateData,
                                  );
                                  setSheetState(() {
                                    isResendingOtp = false;
                                    singleOtpController.clear();
                                    oldOtpController.clear();
                                    newOtpController.clear();
                                  });
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEmailChange
                                              ? 'New OTP codes sent to $oldEmail and $newEmail'
                                              : 'New 6-digit OTP sent to $oldEmail',
                                          style: GoogleFonts.poppins(),
                                        ),
                                        backgroundColor: buttonColor,
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() {
                                    isResendingOtp = false;
                                    otpError = 'Failed to resend OTP. Please try again.';
                                  });
                                }
                              },
                        child: isResendingOtp
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 1.5),
                              )
                            : Text(
                                'Resend Code',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: buttonColor,
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBF9),
      appBar: AppBar(
        title: Text(
          'Edit Profile',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E272C),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF1E272C)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personal Details',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // First Name
                  CustomTextField(
                    controller: _firstNameController,
                    labelText: 'First Name',
                    hintText: 'Enter your first name',
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'First name is required';
                      }
                      return null;
                    },
                  ),

                  // Last Name
                  CustomTextField(
                    controller: _lastNameController,
                    labelText: 'Last Name',
                    hintText: 'Enter your last name',
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Last name is required';
                      }
                      return null;
                    },
                  ),

                  // Username
                  CustomTextField(
                    controller: _usernameController,
                    labelText: 'Username',
                    hintText: 'Enter username',
                    prefixIcon: Icons.alternate_email_rounded,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Username is required';
                      }
                      if (value.trim().length < 3) {
                        return 'Username must be at least 3 characters';
                      }
                      return null;
                    },
                  ),

                  // Email
                  CustomTextField(
                    controller: _emailController,
                    labelText: 'Email Address',
                    hintText: 'name@example.com',
                    prefixIcon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Email is required';
                      }
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value.trim())) {
                        return 'Please enter a valid email address';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),
                  Text(
                    'Health & Body Metrics',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Age, Height, Weight in a responsive row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: _ageController,
                          labelText: 'Age',
                          hintText: '25',
                          prefixIcon: Icons.calendar_today_rounded,
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Req';
                            }
                            final parsed = int.tryParse(value);
                            if (parsed == null || parsed <= 0 || parsed > 120) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          controller: _heightController,
                          labelText: 'Height (cm)',
                          hintText: '175',
                          prefixIcon: Icons.height_rounded,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Req';
                            }
                            final parsed = double.tryParse(value);
                            if (parsed == null || parsed <= 50 || parsed > 250) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          controller: _weightController,
                          labelText: 'Weight (kg)',
                          hintText: '70',
                          prefixIcon: Icons.scale_rounded,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Req';
                            }
                            final parsed = double.tryParse(value);
                            if (parsed == null || parsed <= 10 || parsed > 300) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),

                  // Blood Group Dropdown
                  const SizedBox(height: 12),
                  Text(
                    'Blood Group',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E272C),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey[200]!, width: 1.5),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedBloodGroup,
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey),
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF1E272C),
                        ),
                        items: _bloodGroups.map((group) {
                          return DropdownMenuItem(
                            value: group,
                            child: Text(group),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedBloodGroup = val;
                            });
                          }
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Health conditions
                  CustomTextField(
                    controller: _conditionsController,
                    labelText: 'Health Concerns',
                    hintText: 'e.g. Diabetes, High Blood Pressure (comma separated)',
                    prefixIcon: Icons.medical_services_outlined,
                    textInputAction: TextInputAction.done,
                  ),

                  const SizedBox(height: 32),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2ECC71),
                        foregroundColor: Colors.white,
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isLoading
                          ? const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                            )
                          : Text(
                              'Save Changes',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.1),
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2ECC71)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

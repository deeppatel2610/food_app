import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/logic/user_provider.dart';
import '../../data/datasources/profile_remote_datasource.dart';

class ProfileOtpBottomSheet extends StatefulWidget {
  final ProfileService profileService;
  final bool isEmailChange;
  final String oldEmail;
  final String? newEmail;
  final Map<String, dynamic> Function() buildUpdatePayload;
  final ScaffoldMessengerState rootMessenger;
  final NavigatorState rootNavigator;

  const ProfileOtpBottomSheet({
    super.key,
    required this.profileService,
    required this.isEmailChange,
    required this.oldEmail,
    this.newEmail,
    required this.buildUpdatePayload,
    required this.rootMessenger,
    required this.rootNavigator,
  });

  @override
  State<ProfileOtpBottomSheet> createState() => _ProfileOtpBottomSheetState();
}

class _ProfileOtpBottomSheetState extends State<ProfileOtpBottomSheet> {
  final _singleOtpController = TextEditingController();
  final _oldOtpController = TextEditingController();
  final _newOtpController = TextEditingController();

  final _singleOtpFocusNode = FocusNode();
  final _oldOtpFocusNode = FocusNode();
  final _newOtpFocusNode = FocusNode();

  bool _isVerifyingOtp = false;
  bool _isResendingOtp = false;
  String? _otpError;

  @override
  void dispose() {
    _singleOtpController.dispose();
    _oldOtpController.dispose();
    _newOtpController.dispose();
    _singleOtpFocusNode.dispose();
    _oldOtpFocusNode.dispose();
    _newOtpFocusNode.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    Map<String, dynamic> verifyPayload;

    if (widget.isEmailChange) {
      final oldOtp = _oldOtpController.text.trim();
      final newOtp = _newOtpController.text.trim();
      if (oldOtp.length < 6 || newOtp.length < 6) {
        setState(() {
          _otpError = 'Please enter both 6-digit OTP codes.';
        });
        return;
      }
      verifyPayload = {
        'old_email_otp': oldOtp,
        'new_email_otp': newOtp,
      };
    } else {
      final otp = _singleOtpController.text.trim();
      if (otp.length < 6) {
        setState(() {
          _otpError = 'Please enter the 6-digit OTP code.';
        });
        return;
      }
      verifyPayload = {'otp': otp};
    }

    setState(() {
      _isVerifyingOtp = true;
      _otpError = null;
    });

    final userProvider = Provider.of<UserProvider>(context, listen: false);

    try {
      final userToken = await AuthRepository.getStoredToken() ?? '';
      final verifyResult = await widget.profileService.verifyProfileUpdateOtp(
        token: userToken,
        payload: verifyPayload,
      );

      final rawUser = (verifyResult['data'] is Map<String, dynamic>)
          ? verifyResult['data'] as Map<String, dynamic>
          : (verifyResult['user'] is Map<String, dynamic>
              ? verifyResult['user'] as Map<String, dynamic>
              : verifyResult);

      final updatedUser = UserModel.fromJson(rawUser);
      await LocalStorageService.saveUserData(updatedUser.toJson());
      userProvider.setUser(updatedUser);

      if (mounted) {
        Navigator.pop(context);
      }

      widget.rootMessenger.showSnackBar(
        SnackBar(
          content: Text(
            verifyResult['message'] ?? 'Profile updated successfully!',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: const Color(0xFF27AE60),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      widget.rootNavigator.pop(true);
    } on ApiException catch (err) {
      setState(() {
        _isVerifyingOtp = false;
        _otpError = err.message;
      });
    } catch (err) {
      setState(() {
        _isVerifyingOtp = false;
        _otpError = 'Invalid or expired OTP. Please try again.';
      });
    }
  }

  Future<void> _resendOtp(Color buttonColor) async {
    setState(() {
      _isResendingOtp = true;
      _otpError = null;
    });
    try {
      final userToken = await AuthRepository.getStoredToken() ?? '';
      final updateData = widget.buildUpdatePayload();
      await widget.profileService.requestProfileUpdate(
        token: userToken,
        updateData: updateData,
      );
      setState(() {
        _isResendingOtp = false;
        _singleOtpController.clear();
        _oldOtpController.clear();
        _newOtpController.clear();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEmailChange
                  ? 'New OTP codes sent to ${widget.oldEmail} and ${widget.newEmail}'
                  : 'New 6-digit OTP sent to ${widget.oldEmail}',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: buttonColor,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } on ApiException catch (err) {
      setState(() {
        _isResendingOtp = false;
        _otpError = err.message;
      });
    } catch (e) {
      setState(() {
        _isResendingOtp = false;
        _otpError = 'Failed to resend OTP. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color themeColor = widget.isEmailChange
        ? const Color(0xFFE67E22)
        : const Color(0xFF2ECC71);
    final Color buttonColor = widget.isEmailChange
        ? const Color(0xFFD35400)
        : const Color(0xFF27AE60);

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
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
            Center(
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: themeColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  widget.isEmailChange
                      ? Icons.security_rounded
                      : Icons.mark_email_read_outlined,
                  size: 36,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.isEmailChange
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
            Text(
              widget.isEmailChange
                  ? 'To change your email, enter both codes sent to:\n1) ${widget.oldEmail}\n2) ${widget.newEmail ?? ''}'
                  : 'Enter the 6-digit code sent to\n${widget.oldEmail}',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            if (widget.isEmailChange) ...[
              Text(
                'Current Email Code (${widget.oldEmail})',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E272C),
                ),
              ),
              const SizedBox(height: 6),
              _buildOtpInputField(
                controller: _oldOtpController,
                focusNode: _oldOtpFocusNode,
                autofocus: true,
                textInputAction: TextInputAction.next,
                themeColor: themeColor,
              ),
              const SizedBox(height: 14),
              Text(
                'New Email Code (${widget.newEmail ?? ''})',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E272C),
                ),
              ),
              const SizedBox(height: 6),
              _buildOtpInputField(
                controller: _newOtpController,
                focusNode: _newOtpFocusNode,
                autofocus: false,
                textInputAction: TextInputAction.done,
                themeColor: themeColor,
              ),
            ] else ...[
              TextField(
                controller: _singleOtpController,
                focusNode: _singleOtpFocusNode,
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
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: Colors.grey[300]!, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: themeColor, width: 2),
                  ),
                ),
                onChanged: (_) {
                  if (_otpError != null) setState(() => _otpError = null);
                },
              ),
            ],
            if (_otpError != null) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 16, color: Colors.red),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _otpError!,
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
                onPressed: _isVerifyingOtp ? null : _verifyOtp,
                child: _isVerifyingOtp
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        widget.isEmailChange
                            ? 'Verify & Save Changes'
                            : 'Confirm & Update Profile',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Didn't receive the code? ",
                  style: GoogleFonts.poppins(
                      fontSize: 13, color: Colors.grey[600]),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _isResendingOtp || _isVerifyingOtp
                      ? null
                      : () => _resendOtp(buttonColor),
                  child: _isResendingOtp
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
  }

  Widget _buildOtpInputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool autofocus,
    required TextInputAction textInputAction,
    required Color themeColor,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: textInputAction,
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
        hintStyle:
            GoogleFonts.poppins(letterSpacing: 8, color: Colors.grey[400]),
        filled: true,
        fillColor: const Color(0xFFF9FAF9),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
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
        if (_otpError != null) setState(() => _otpError = null);
      },
    );
  }
}

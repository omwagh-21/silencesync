import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../custom_config.dart';
import '../../home/presentation/home_page.dart';
import '../data/auth_link_service.dart';
import '../data/auth_repository.dart';
import 'forgot_password_dialog.dart';
import 'widgets/user_agreement_dialog.dart';

enum SignUpStage {
  inputDetails, // Ask for Name & Email only
  awaitingVerification, // Verification email sent, option to verify or resend
  setPassword, // Email verified, now set permanent password
}

class LoginScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const LoginScreen({super.key, this.authRepository});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final AuthRepository _authRepo;
  bool _isSignUp = false;
  SignUpStage _signUpStage = SignUpStage.inputDetails;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _isCheckingVerification = false;
  bool _isResendingEmail = false;
  bool _agreeToPolicy = false;
  bool _agreementError = false;
  String? _errorMessage;
  String? _successMessage;

  // Countdown timer for resending verification email
  int _resendCountdown = 0;
  Timer? _countdownTimer;
  StreamSubscription<String>? _authLinkSubscription;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _verificationLinkController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _authRepo = widget.authRepository ?? AuthRepository();
    if (_authRepo.isAccountSuspended) {
      _errorMessage = _authRepo.suspensionMessage ?? 'Your account has been suspended.';
      if (_authRepo.suspendedEmail != null && _authRepo.suspendedEmail!.isNotEmpty) {
        _emailController.text = _authRepo.suspendedEmail!;
      }
    } else {
      final pending = _authRepo.pendingRegistration;
      if (pending != null && !pending.isExpired) {
        _isSignUp = true;
        _nameController.text = pending.name;
        _emailController.text = pending.email;
        _signUpStage = pending.alreadyVerified
            ? SignUpStage.setPassword
            : SignUpStage.awaitingVerification;
        if (pending.alreadyVerified) {
          _successMessage = 'Email verified! Please set your new password.';
        }
      }
    }
    _initIncomingAuthLinks();
  }

  Future<void> _initIncomingAuthLinks() async {
    _authLinkSubscription =
        AuthLinkService.instance.linkStream.listen(_handleIncomingEmailLink);
    final initialLink = await AuthLinkService.instance.getInitialLink();
    if (initialLink != null && mounted) {
      await _handleIncomingEmailLink(initialLink);
    }
  }

  Future<void> _handleIncomingEmailLink(String link) async {
    if (!mounted || !_authRepo.isEmailVerificationLink(link)) return;
    setState(() {
      _isSignUp = true;
      _signUpStage = SignUpStage.awaitingVerification;
      _isCheckingVerification = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final verified = await _authRepo.verifyEmailLink(
        link: link,
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      final pending = _authRepo.pendingRegistration;
      if (pending != null) {
        _nameController.text = pending.name;
        _emailController.text = pending.email;
      }
      if (verified) {
        _verificationLinkController.clear();
        setState(() {
          _isCheckingVerification = false;
          _signUpStage = SignUpStage.setPassword;
          _successMessage = 'Email verified! Please set your new password.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCheckingVerification = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _authLinkSubscription?.cancel();
    _countdownTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _verificationLinkController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    setState(() => _resendCountdown = 30);
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendCountdown = 0);
      } else {
        if (mounted) setState(() => _resendCountdown--);
      }
    });
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const HomePage(),
        transitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  // --- Sign In Action ---
  Future<void> _submitSignIn() async {
    if (!_agreeToPolicy) {
      setState(() {
        _agreementError = true;
        _errorMessage = 'Please accept the User Agreement and Privacy Policy to sign in.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
      _agreementError = false;
    });

    try {
      await _authRepo.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      _navigateToHome();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Step 1: Initiate Sign Up ---
  Future<void> _initiateSignUp() async {
    if (!_agreeToPolicy) {
      setState(() {
        _agreementError = true;
        _errorMessage = 'Please accept the User Agreement and Privacy Policy to create an account.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
      _agreementError = false;
    });

    try {
      final name = _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : _emailController.text.split('@').first;

      final pending = await _authRepo.initiateRegistration(
        name: name,
        email: _emailController.text,
      );

      if (!mounted) return;

      if (pending.alreadyVerified) {
        setState(() {
          _isLoading = false;
          _signUpStage = SignUpStage.setPassword;
          _successMessage = 'Email already verified! Please set your new password.';
        });
      } else {
        _startResendCountdown();
        setState(() {
          _isLoading = false;
          _signUpStage = SignUpStage.awaitingVerification;
          _successMessage = pending.linkRecentlySent
              ? 'A verification link was recently sent to ${_emailController.text.trim()}. Please check your inbox or wait to resend.'
              : 'Verification link sent to ${_emailController.text.trim()}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Resend Verification Email ---
  Future<void> _resendVerification() async {
    if (_resendCountdown > 0) return;

    setState(() {
      _isResendingEmail = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final pending = await _authRepo.resendVerificationEmail();
      if (!mounted) return;
      if (pending.alreadyVerified) {
        setState(() {
          _isResendingEmail = false;
          _signUpStage = SignUpStage.setPassword;
          _successMessage = 'Email already verified! Please set your new password.';
        });
      } else {
        _startResendCountdown();
        setState(() {
          _isResendingEmail = false;
          _successMessage = pending.linkRecentlySent
              ? 'A verification link was recently sent. Please check your inbox or wait a moment.'
              : 'Verification email resent successfully!';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isResendingEmail = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Check If Email Is Verified ---
  Future<void> _checkEmailVerification() async {
    setState(() {
      _isCheckingVerification = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final pastedLink = _verificationLinkController.text.trim();
      final isVerified = pastedLink.isNotEmpty
          ? await _authRepo.verifyEmailLink(
              link: pastedLink,
              email: _emailController.text.trim(),
            )
          : await _authRepo.checkEmailVerified();
      if (!mounted) return;
      if (isVerified) {
        _verificationLinkController.clear();
        setState(() {
          _isCheckingVerification = false;
          _signUpStage = SignUpStage.setPassword;
          _successMessage = 'Email verified! Please set your new password.';
        });
      } else {
        setState(() {
          _isCheckingVerification = false;
          _errorMessage = 'Email not yet verified. Open the verification link from your inbox, or paste it above and tap "I\'ve Verified Email".';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCheckingVerification = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Step 2: Finalize Sign Up ---
  Future<void> _completeSignUpWithPassword() async {
    if (!_agreeToPolicy) {
      setState(() {
        _agreementError = true;
        _errorMessage = 'Please accept the User Agreement and Privacy Policy to complete registration.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _agreementError = false;
    });

    try {
      await _authRepo.completeRegistrationWithPassword(
        newPassword: _passwordController.text,
      );
      _navigateToHome();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Continue with Google ---
  Future<void> _continueWithGoogle() async {
    if (!_agreeToPolicy) {
      setState(() {
        _agreementError = true;
        _errorMessage = 'Please accept the User Agreement and Privacy Policy to continue with Google.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
      _agreementError = false;
    });

    try {
      final user = await _authRepo.signInWithGoogle();
      if (user != null) {
        _navigateToHome();
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  // --- Continue as Guest (Demo Mode) ---
  Future<void> _signInAsGuest() async {
    if (!_agreeToPolicy) {
      setState(() {
        _agreementError = true;
        _errorMessage = 'Please accept the User Agreement and Privacy Policy to continue as Guest.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
      _agreementError = false;
    });

    try {
      await _authRepo.signInAsGuest();
      _navigateToHome();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg, vertical: Spacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Brand Logo & Header
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Spacing.radiusLg),
                      color: cardBg,
                      border: Border.all(
                        color: borderColor,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDark ? const Color(0x28000000) : const Color(0x0A0F172A),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                        padding: const EdgeInsets.all(Spacing.sm),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                          child: Image.asset(
                            'assets/images/silencesync_heritage_refresh.png',
                            cacheWidth: (72 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                            cacheHeight: (72 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.volume_off_rounded,
                              size: 32,
                              color: primaryAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Spacing.md),
                      Text(
                        CustomConfig.appName,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textPrimary,
                          fontSize: CustomConfig.headlineLargeFontSize,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        CustomConfig.appTagline,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: Spacing.xl),

                      // Auth Container Card
                      Container(
                        padding: const EdgeInsets.all(Spacing.lg),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(Spacing.radiusXl),
                          border: Border.all(color: borderColor, width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: isDark ? const Color(0x35000000) : const Color(0x08182230),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Sign In vs Create Account Tab Switcher
                              if (!_isSignUp || _signUpStage == SignUpStage.inputDetails) ...[
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _AuthTabButton(
                                          label: 'Sign In',
                                          isSelected: !_isSignUp,
                                          onTap: () {
                                            setState(() {
                                              _isSignUp = false;
                                              _signUpStage = SignUpStage.inputDetails;
                                              _errorMessage = null;
                                              _successMessage = null;
                                              _agreementError = false;
                                            });
                                          },
                                        ),
                                      ),
                                      Expanded(
                                        child: _AuthTabButton(
                                          label: 'Create Account',
                                          isSelected: _isSignUp,
                                          onTap: () {
                                            setState(() {
                                              _isSignUp = true;
                                              _signUpStage = SignUpStage.inputDetails;
                                              _errorMessage = null;
                                              _successMessage = null;
                                              _agreementError = false;
                                            });
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: Spacing.lg),
                              ],

                              // Error Banner
                              if (_errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(Spacing.sm + 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.error.withValues(alpha: isDark ? 0.16 : 0.10),
                                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
                                    border: Border.all(
                                      color: AppColors.error.withValues(alpha: 0.5),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        _errorMessage!.toLowerCase().contains('suspended')
                                            ? Icons.block_rounded
                                            : Icons.error_outline_rounded,
                                        color: AppColors.error,
                                        size: 19,
                                      ),
                                      const SizedBox(width: Spacing.sm + 2),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (_errorMessage!.toLowerCase().contains('suspended')) ...[
                                              Text(
                                                'Account Suspended',
                                                style: TextStyle(
                                                  fontFamily: AppTypography.fontFamily,
                                                  color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                            ],
                                            Text(
                                              _errorMessage!,
                                              style: TextStyle(
                                                fontFamily: AppTypography.fontFamily,
                                                color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: Spacing.md),
                              ],

                              // Success Banner
                              if (_successMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(Spacing.sm + 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: isDark ? 0.16 : 0.10),
                                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
                                    border: Border.all(
                                      color: AppColors.success.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 18),
                                      const SizedBox(width: Spacing.sm + 2),
                                      Expanded(
                                        child: Text(
                                          _successMessage!,
                                          style: TextStyle(
                                            fontFamily: AppTypography.fontFamily,
                                            color: isDark ? const Color(0xFFA7E8D0) : const Color(0xFF166534),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: Spacing.md),
                              ],

                              // Form Stage Switcher
                              if (!_isSignUp)
                                _buildSignInForm(context, isDark, primaryAccent, textSecondary)
                              else if (_signUpStage == SignUpStage.inputDetails)
                                _buildSignUpDetailsForm(context, isDark, primaryAccent, textSecondary)
                              else if (_signUpStage == SignUpStage.awaitingVerification)
                                _buildAwaitingVerificationView(context, isDark, primaryAccent, textPrimary, textSecondary, borderColor)
                              else if (_signUpStage == SignUpStage.setPassword)
                                _buildSetPasswordForm(context, isDark, primaryAccent, textPrimary, textSecondary),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =================== SIGN IN FORM ===================
  Widget _buildSignInForm(
    BuildContext context,
    bool isDark,
    Color primaryAccent,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInputField(
          context: context,
          controller: _emailController,
          hint: 'Email address',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your email';
            if (!val.contains('@') || !val.contains('.')) return 'Please enter a valid email address';
            return null;
          },
        ),
        const SizedBox(height: Spacing.sm + 4),

        _buildInputField(
          context: context,
          controller: _passwordController,
          hint: 'Password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: textSecondary,
              size: 20,
            ),
            splashRadius: 20,
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) return 'Please enter your password';
            if (val.length < 6) return 'Password must be at least 6 characters';
            return null;
          },
        ),

        // Forgot Password Link
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => ForgotPasswordDialog.show(context, _authRepo),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: Spacing.xs, horizontal: Spacing.xs),
              minimumSize: const Size(48, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Forgot password?',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: primaryAccent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: Spacing.xs),

        // Agreement Policy Checkbox
        _buildAgreementPolicyCheckbox(context, isDark, primaryAccent, textSecondary),

        // Sign In Button
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusButton)),
            elevation: 0,
          ),
          onPressed: _isLoading ? null : _submitSignIn,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  'Sign In',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        const SizedBox(height: Spacing.lg),

        _buildOrDivider(context),
        const SizedBox(height: Spacing.md),

        // Continue with Google Button
        _buildContinueWithGoogleButton(context, isDark),
        const SizedBox(height: Spacing.sm + 4),

        // Guest Demo Button
        Center(
          child: TextButton.icon(
            onPressed: _isLoading ? null : _signInAsGuest,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            icon: Icon(Icons.person_outline_rounded, size: 18, color: textSecondary),
            label: Text(
              'Continue as Guest (Demo Mode)',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 1 ===================
  Widget _buildSignUpDetailsForm(
    BuildContext context,
    bool isDark,
    Color primaryAccent,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInputField(
          context: context,
          controller: _nameController,
          hint: 'Your full name',
          icon: Icons.person_outline_rounded,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your name';
            return null;
          },
        ),
        const SizedBox(height: Spacing.sm + 4),

        _buildInputField(
          context: context,
          controller: _emailController,
          hint: 'Email address',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your email';
            if (!val.contains('@') || !val.contains('.')) return 'Please enter a valid email address';
            return null;
          },
        ),
        const SizedBox(height: Spacing.sm + 4),

        Container(
          padding: const EdgeInsets.all(Spacing.sm + 4),
          decoration: BoxDecoration(
            color: primaryAccent.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
            border: Border.all(color: primaryAccent.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: primaryAccent, size: 17),
              const SizedBox(width: Spacing.sm + 2),
              Expanded(
                child: Text(
                  'We will send a verification link to your email. You can configure your permanent password once verified.',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    color: textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),

        // Agreement Policy Checkbox
        _buildAgreementPolicyCheckbox(context, isDark, primaryAccent, textSecondary),

        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: primaryAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusButton)),
            elevation: 0,
          ),
          onPressed: _isLoading ? null : _initiateSignUp,
          icon: _isLoading
              ? const SizedBox.shrink()
              : const Icon(Icons.send_rounded, size: 17),
          label: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  'Send Verification Email',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        const SizedBox(height: Spacing.lg),

        _buildOrDivider(context),
        const SizedBox(height: Spacing.md),

        _buildContinueWithGoogleButton(context, isDark),
        const SizedBox(height: Spacing.sm + 4),

        // Guest Demo Button
        Center(
          child: TextButton.icon(
            onPressed: _isLoading ? null : _signInAsGuest,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            icon: Icon(Icons.person_outline_rounded, size: 18, color: textSecondary),
            label: Text(
              'Continue as Guest (Demo Mode)',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 2 ===================
  Widget _buildAwaitingVerificationView(
    BuildContext context,
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
    Color borderColor,
  ) {
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.mutedText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryAccent.withValues(alpha: isDark ? 0.16 : 0.10),
              border: Border.all(color: primaryAccent, width: 1.5),
            ),
            child: Icon(Icons.mark_email_unread_rounded, color: primaryAccent, size: 26),
          ),
        ),
        const SizedBox(height: Spacing.md),
        Text(
          'Verify Your Email',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          'We have sent a verification link to:',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: Spacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            _emailController.text.trim(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              color: primaryAccent,
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
        ),
        const SizedBox(height: Spacing.sm + 4),
        Text(
          'Open the link sent to your inbox to verify. If it opened in a browser, paste it below and tap continue.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textMuted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: Spacing.md),

        TextField(
          key: const Key('verification_link_field'),
          controller: _verificationLinkController,
          keyboardType: TextInputType.url,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textPrimary,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            hintText: 'Paste verification link (if opened in browser)',
            prefixIcon: Icon(Icons.link_rounded, color: textMuted, size: 19),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
        const SizedBox(height: Spacing.md),

        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: primaryAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusButton)),
            elevation: 0,
          ),
          onPressed: _isCheckingVerification ? null : _checkEmailVerification,
          icon: _isCheckingVerification
              ? const SizedBox.shrink()
              : const Icon(Icons.check_circle_outline_rounded, size: 18),
          label: _isCheckingVerification
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  "I've Verified Email",
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        const SizedBox(height: Spacing.sm + 4),

        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: textPrimary,
            side: BorderSide(color: borderColor),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
            backgroundColor: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
          ),
          onPressed: (_resendCountdown > 0 || _isResendingEmail) ? null : _resendVerification,
          icon: _isResendingEmail
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(Icons.replay_rounded, size: 17, color: primaryAccent),
          label: Text(
            _resendCountdown > 0
                ? 'Resend Email ($_resendCountdown s)'
                : 'Resend Verification Email',
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: Spacing.sm),

        Center(
          child: TextButton.icon(
            onPressed: () async {
              await _authRepo.cancelPendingRegistration();
              if (!mounted) return;
              _verificationLinkController.clear();
              setState(() {
                _signUpStage = SignUpStage.inputDetails;
                _errorMessage = null;
                _successMessage = null;
              });
            },
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
            ),
            icon: Icon(Icons.arrow_back_rounded, size: 16, color: textSecondary),
            label: Text(
              'Change Email Address',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 3 ===================
  Widget _buildSetPasswordForm(
    BuildContext context,
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.success.withValues(alpha: isDark ? 0.16 : 0.10),
              border: Border.all(color: AppColors.success, width: 1.5),
            ),
            child: const Icon(Icons.lock_open_rounded, color: AppColors.success, size: 24),
          ),
        ),
        const SizedBox(height: Spacing.md),
        Text(
          'Set Your Password',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          'Email verified! Choose a permanent password for ${CustomConfig.appName}.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textSecondary,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: Spacing.lg),

        _buildInputField(
          context: context,
          controller: _passwordController,
          hint: 'Create password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: textSecondary,
              size: 20,
            ),
            splashRadius: 20,
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) return 'Please enter a password';
            if (val.length < 6) return 'Password must be at least 6 characters';
            return null;
          },
        ),
        const SizedBox(height: Spacing.sm + 4),

        _buildInputField(
          context: context,
          controller: _confirmPasswordController,
          hint: 'Confirm password',
          icon: Icons.lock_reset_rounded,
          obscureText: _obscureConfirmPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: textSecondary,
              size: 20,
            ),
            splashRadius: 20,
            onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
          ),
          validator: (val) {
            if (val != _passwordController.text) return 'Passwords do not match';
            return null;
          },
        ),
        const SizedBox(height: Spacing.md),

        // Agreement Policy Checkbox
        _buildAgreementPolicyCheckbox(context, isDark, primaryAccent, textSecondary),

        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusButton)),
            elevation: 0,
          ),
          onPressed: _isLoading ? null : _completeSignUpWithPassword,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  'Complete Setup',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ],
    );
  }

  // --- Agreement Policy Checkbox ---
  Widget _buildAgreementPolicyCheckbox(
    BuildContext context,
    bool isDark,
    Color primaryAccent,
    Color textSecondary,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final errorColor = isDark ? const Color(0xFFFCA5A5) : AppColors.error;
    final hasError = _agreementError && !_agreeToPolicy;

    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: hasError
            ? AppColors.error.withValues(alpha: isDark ? 0.14 : 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(Spacing.radiusSm),
        border: hasError
            ? Border.all(color: AppColors.error.withValues(alpha: 0.5), width: 1)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  key: const Key('agreement_policy_checkbox'),
                  value: _agreeToPolicy,
                  activeColor: primaryAccent,
                  checkColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  side: BorderSide(
                    color: hasError ? AppColors.error : borderColor,
                    width: 1.5,
                  ),
                  onChanged: (val) {
                    setState(() {
                      _agreeToPolicy = val ?? false;
                      if (_agreeToPolicy) {
                        _agreementError = false;
                        if (_errorMessage != null && _errorMessage!.contains('Agreement')) {
                          _errorMessage = null;
                        }
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: Spacing.xs + 2),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _agreeToPolicy = !_agreeToPolicy;
                      if (_agreeToPolicy) {
                        _agreementError = false;
                        if (_errorMessage != null && _errorMessage!.contains('Agreement')) {
                          _errorMessage = null;
                        }
                      }
                    });
                  },
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'I agree to the ',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () {
                          UserAgreementDialog.show(
                            context,
                            onAccept: () {
                              setState(() {
                                _agreeToPolicy = true;
                                _agreementError = false;
                                if (_errorMessage != null && _errorMessage!.contains('Agreement')) {
                                  _errorMessage = null;
                                }
                              });
                            },
                          );
                        },
                        child: Text(
                          'User Agreement',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: primaryAccent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor: primaryAccent,
                          ),
                        ),
                      ),
                      Text(
                        ' & ',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () {
                          UserAgreementDialog.show(
                            context,
                            onAccept: () {
                              setState(() {
                                _agreeToPolicy = true;
                                _agreementError = false;
                                if (_errorMessage != null && _errorMessage!.contains('Agreement')) {
                                  _errorMessage = null;
                                }
                              });
                            },
                          );
                        },
                        child: Text(
                          'Privacy Policy',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: primaryAccent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor: primaryAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (hasError) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Text(
                'Please check this box to agree before continuing.',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  color: errorColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Reusable OR Divider ---
  Widget _buildOrDivider(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.mutedText;

    return Row(
      children: [
        Expanded(child: Divider(color: borderColor, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm + 4),
          child: Text(
            'OR',
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              color: textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Expanded(child: Divider(color: borderColor, height: 1)),
      ],
    );
  }

  // --- Continue with Google Button ---
  Widget _buildContinueWithGoogleButton(BuildContext context, bool isDark) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: textPrimary,
        side: BorderSide(color: borderColor),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusButton)),
        backgroundColor: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
      ),
      onPressed: _isLoading ? null : _continueWithGoogle,
      icon: _buildGoogleGIcon(),
      label: Text(
        'Continue with Google',
        style: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildGoogleGIcon() {
    return Container(
      width: 20,
      height: 20,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 13,
          fontWeight: FontWeight.w800,
          fontFamily: 'Roboto',
        ),
      ),
    );
  }

  Widget _buildInputField({
    required BuildContext context,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.mutedText;
    final inputFill = isDark ? AppColors.darkInputFill : AppColors.lightInputFill;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: textPrimary,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: textMuted,
          fontSize: 14,
        ),
        prefixIcon: Icon(icon, color: textSecondary, size: 19),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: inputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          borderSide: BorderSide(color: primaryAccent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),
      validator: validator,
    );
  }
}

class _AuthTabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _AuthTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Spacing.radiusSm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: isDark ? const Color(0x33000000) : const Color(0x0C182230),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: isSelected ? primaryAccent : textSecondary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

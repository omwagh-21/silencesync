import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../home/presentation/home_page.dart';
import '../data/auth_repository.dart';
import 'forgot_password_dialog.dart';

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
  String? _errorMessage;
  String? _successMessage;

  // Countdown timer for resending verification email
  int _resendCountdown = 0;
  Timer? _countdownTimer;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _authRepo = widget.authRepository ?? AuthRepository();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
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
        transitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  // --- Sign In Action ---
  Future<void> _submitSignIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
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
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final name = _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : _emailController.text.split('@').first;

      await _authRepo.initiateRegistration(
        name: name,
        email: _emailController.text,
      );

      _startResendCountdown();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _signUpStage = SignUpStage.awaitingVerification;
          _successMessage = 'Verification link sent to ${_emailController.text.trim()}';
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
      await _authRepo.resendVerificationEmail();
      _startResendCountdown();
      if (mounted) {
        setState(() {
          _isResendingEmail = false;
          _successMessage = 'Verification email resent successfully!';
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
    });

    try {
      final isVerified = await _authRepo.checkEmailVerified();
      if (isVerified) {
        if (mounted) {
          setState(() {
            _isCheckingVerification = false;
            _signUpStage = SignUpStage.setPassword;
            _successMessage = 'Email verified! Please set your new password.';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isCheckingVerification = false;
            _errorMessage = 'Email not yet verified. Please tap the verification link in your inbox or tap "Resend Email".';
          });
        }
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
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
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
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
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
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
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
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Stack(
        children: [
          // Ambient Glow Background
          Positioned(
            top: -120,
            right: -100,
            child: _GlowOrb(color: AppColors.primary.withValues(alpha: 0.25), size: 380),
          ),
          Positioned(
            bottom: -150,
            left: -120,
            child: _GlowOrb(color: AppColors.secondary.withValues(alpha: 0.2), size: 400),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Brand Logo & Header
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: AppColors.darkCard,
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4), width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/images/silencesync_logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => const Icon(
                            Icons.volume_off_rounded,
                            size: 38,
                            color: AppColors.primaryLight,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Smart Phone Silencer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Smart Phone Silencer Application',
                      style: TextStyle(
                        color: AppColors.darkTextSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Auth Container Card
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.darkCard,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.darkBorder, width: 1.2),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x35000000),
                            blurRadius: 24,
                            offset: Offset(0, 10),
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
                                  color: AppColors.darkInputFill,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.darkBorder),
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
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            // Error Banner
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.errorRed.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.errorRed),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.error_outline_rounded, color: Color(0xFFFF5252), size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(color: Color(0xFFFFCDD2), fontSize: 12.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Success Banner
                            if (_successMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.accentGreen.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.accentGreen),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_circle_outline_rounded, color: AppColors.accentGreen, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _successMessage!,
                                        style: const TextStyle(color: Color(0xFFA7F3D0), fontSize: 12.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Form Stage Switcher
                            if (!_isSignUp)
                              _buildSignInForm()
                            else if (_signUpStage == SignUpStage.inputDetails)
                              _buildSignUpDetailsForm()
                            else if (_signUpStage == SignUpStage.awaitingVerification)
                              _buildAwaitingVerificationView()
                            else if (_signUpStage == SignUpStage.setPassword)
                              _buildSetPasswordForm(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =================== SIGN IN FORM ===================
  Widget _buildSignInForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInputField(
          controller: _emailController,
          hint: 'Email Address',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your email';
            if (!val.contains('@') || !val.contains('.')) return 'Please enter a valid email address';
            return null;
          },
        ),
        const SizedBox(height: 14),

        _buildInputField(
          controller: _passwordController,
          hint: 'Password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: AppColors.darkTextSecondary,
              size: 20,
            ),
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
              padding: const EdgeInsets.symmetric(vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Forgot password?',
              style: TextStyle(
                color: AppColors.primaryLight,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Sign In Button
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 3,
          ),
          onPressed: _isLoading ? null : _submitSignIn,
          child: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text('Sign In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 20),

        _buildOrDivider(),
        const SizedBox(height: 18),

        // Continue with Google Button
        _buildContinueWithGoogleButton(),
        const SizedBox(height: 12),

        // Guest Demo Button
        Center(
          child: TextButton.icon(
            onPressed: _isLoading ? null : _signInAsGuest,
            icon: const Icon(Icons.person_outline_rounded, size: 18, color: AppColors.darkTextSecondary),
            label: const Text(
              'Continue as Guest (Demo Mode)',
              style: TextStyle(
                color: AppColors.darkTextSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 1 ===================
  Widget _buildSignUpDetailsForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInputField(
          controller: _nameController,
          hint: 'Your Full Name',
          icon: Icons.person_outline_rounded,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your name';
            return null;
          },
        ),
        const SizedBox(height: 14),

        _buildInputField(
          controller: _emailController,
          hint: 'Email Address',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Please enter your email';
            if (!val.contains('@') || !val.contains('.')) return 'Please enter a valid email address';
            return null;
          },
        ),
        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: AppColors.primaryLight, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'We will dispatch a verification link to your email. You can configure your permanent password once verified.',
                  style: TextStyle(color: AppColors.darkTextSecondary, fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 3,
          ),
          onPressed: _isLoading ? null : _initiateSignUp,
          icon: _isLoading
              ? const SizedBox.shrink()
              : const Icon(Icons.send_rounded, size: 18),
          label: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text('Send Verification Email', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 20),

        _buildOrDivider(),
        const SizedBox(height: 18),

        _buildContinueWithGoogleButton(),
        const SizedBox(height: 12),

        // Guest Demo Button
        Center(
          child: TextButton.icon(
            onPressed: _isLoading ? null : _signInAsGuest,
            icon: const Icon(Icons.person_outline_rounded, size: 18, color: AppColors.darkTextSecondary),
            label: const Text(
              'Continue as Guest (Demo Mode)',
              style: TextStyle(
                color: AppColors.darkTextSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 2 ===================
  Widget _buildAwaitingVerificationView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.primaryLight, width: 1.5),
            ),
            child: const Icon(Icons.mark_email_unread_rounded, color: AppColors.primaryLight, size: 30),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Verify Your Email',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'We have dispatched a verification link to:',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.darkTextSecondary, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.darkInputFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.darkBorder),
          ),
          child: Text(
            _emailController.text.trim(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryLight,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Please open the verification link sent to your inbox. Once verified, tap the button below to set your password.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.darkTextMuted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 22),

        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 3,
          ),
          onPressed: _isCheckingVerification ? null : _checkEmailVerification,
          icon: _isCheckingVerification
              ? const SizedBox.shrink()
              : const Icon(Icons.check_circle_outline_rounded, size: 18),
          label: _isCheckingVerification
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text("I've Verified Email", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),

        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: AppColors.darkBorder),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: AppColors.darkInputFill,
          ),
          onPressed: (_resendCountdown > 0 || _isResendingEmail) ? null : _resendVerification,
          icon: _isResendingEmail
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Icon(Icons.replay_rounded, size: 18, color: AppColors.primaryLight),
          label: Text(
            _resendCountdown > 0
                ? 'Resend Email ($_resendCountdown s)'
                : 'Resend Verification Email',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),

        Center(
          child: TextButton.icon(
            onPressed: () {
              setState(() {
                _signUpStage = SignUpStage.inputDetails;
                _errorMessage = null;
                _successMessage = null;
              });
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 16, color: AppColors.darkTextSecondary),
            label: const Text(
              'Change Email Address',
              style: TextStyle(color: AppColors.darkTextSecondary, fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }

  // =================== CREATE ACCOUNT: STAGE 3 ===================
  Widget _buildSetPasswordForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accentGreen.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.accentGreen, width: 1.5),
            ),
            child: const Icon(Icons.lock_open_rounded, color: AppColors.accentGreen, size: 28),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Set Your Password',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Your email is verified! Now choose a permanent password for your SilenceSync account.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.darkTextSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 20),

        _buildInputField(
          controller: _passwordController,
          hint: 'Create Password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: AppColors.darkTextSecondary,
              size: 20,
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) return 'Please enter a password';
            if (val.length < 6) return 'Password must be at least 6 characters';
            return null;
          },
        ),
        const SizedBox(height: 14),

        _buildInputField(
          controller: _confirmPasswordController,
          hint: 'Confirm Password',
          icon: Icons.lock_reset_rounded,
          obscureText: _obscureConfirmPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              color: AppColors.darkTextSecondary,
              size: 20,
            ),
            onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
          ),
          validator: (val) {
            if (val != _passwordController.text) return 'Passwords do not match';
            return null;
          },
        ),
        const SizedBox(height: 22),

        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 3,
          ),
          onPressed: _isLoading ? null : _completeSignUpWithPassword,
          child: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text('Set Password & Complete Setup', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  // --- Reusable OR Divider ---
  Widget _buildOrDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.darkBorder, height: 1)),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text('OR', style: TextStyle(color: AppColors.darkTextMuted, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ),
        const Expanded(child: Divider(color: AppColors.darkBorder, height: 1)),
      ],
    );
  }

  // --- Continue with Google Button ---
  Widget _buildContinueWithGoogleButton() {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: AppColors.darkBorder),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: AppColors.darkInputFill,
      ),
      onPressed: _isLoading ? null : _continueWithGoogle,
      icon: _buildGoogleGIcon(),
      label: const Text(
        'Continue with Google',
        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildGoogleGIcon() {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 14,
          fontWeight: FontWeight.w900,
          fontFamily: 'Roboto',
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 14.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.darkTextMuted, fontSize: 14),
        prefixIcon: Icon(icon, color: AppColors.darkTextSecondary, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppColors.darkInputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primaryLight, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.errorRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.errorRed, width: 1.8),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.darkTextSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;

  const _GlowOrb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

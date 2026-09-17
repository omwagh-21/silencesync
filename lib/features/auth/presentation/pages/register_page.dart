import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get_it/get_it.dart';

import '../../../home/presentation/home_page.dart';
import '../bloc/auth_bloc.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final AuthBloc _authBloc;
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  bool _awaitingVerification = false;
  bool _verificationSucceeded = false;
  bool _isFinishingPassword = false;
  Timer? _verificationTimer;

  @override
  void initState() {
    super.initState();
    _authBloc = GetIt.I<AuthBloc>();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _authBloc.close();
    _verificationTimer?.cancel();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_verificationSucceeded) {
      _finishPasswordSetup();
      return;
    }
    _authBloc.add(RegisterRequested(
      name: _name.text.trim(),
      email: _email.text.trim(),
      password: _temporaryPassword(),
    ));
  }

  String _temporaryPassword() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%';
    final random = Random.secure();
    return List.generate(28, (_) => characters[random.nextInt(characters.length)]).join();
  }

  Future<void> _finishPasswordSetup() async {
    setState(() => _isFinishingPassword = true);
    try {
      await FirebaseAuth.instance.currentUser!.updatePassword(_password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created successfully. Welcome to Growth!')),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() => _isFinishingPassword = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Unable to set your password. Please try again.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFinishingPassword = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to complete sign-in. Please try again.')),
      );
    }
  }

  void _startVerificationCheck() {
    _verificationTimer?.cancel();
    _verificationTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkVerification(),
    );
  }

  Future<void> _resendVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('A new verification link was sent to ${user.email}.')),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Could not resend the verification link. Please try again shortly.')),
      );
    }
  }

  Future<void> _recoverExistingAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email?.toLowerCase() != _email.text.trim().toLowerCase()) return;
    await user.reload();
    if (!mounted) return;
    if (FirebaseAuth.instance.currentUser?.emailVerified ?? false) {
      setState(() {
        _awaitingVerification = false;
        _verificationSucceeded = true;
      });
      return;
    }
    setState(() => _awaitingVerification = true);
    _startVerificationCheck();
    await _resendVerification();
  }

  Future<void> _checkVerification() async {
    if (_verificationSucceeded && !_awaitingVerification) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await user.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;
    if (!mounted || refreshedUser == null || !refreshedUser.emailVerified) return;

    _verificationTimer?.cancel();
    setState(() {
      _verificationSucceeded = true;
      _awaitingVerification = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.sizeOf(context).width >= 600 ? 48.0 : 24.0;
    return BlocProvider.value(
      value: _authBloc,
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            setState(() => _awaitingVerification = true);
            _startVerificationCheck();
          }
          if (state is AuthError) {
            _recoverExistingAccount();
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F7EE),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(inset, 18, inset, 26),
                  child: _awaitingVerification
                      ? _VerificationWaiting(
                          email: _email.text.trim(),
                          onCheckNow: _checkVerification,
                          onResend: _resendVerification,
                          isVerified: _verificationSucceeded,
                        )
                      : Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Back to sign in',
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                        ),
                        Center(child: SvgPicture.asset('assets/images/app_logo_mark.svg', width: 76, height: 76)),
                        const SizedBox(height: 14),
                        Text(_verificationSucceeded ? 'Create your password' : 'Create your account', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF174C32), fontSize: 27, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 7),
                        Text(_verificationSucceeded ? 'Your email is verified. Choose a secure password.' : 'Set up Growth to manage your farm with confidence.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6D816F), fontSize: 14)),
                        const SizedBox(height: 28),
                        if (_verificationSucceeded) ...[
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified_rounded, color: Color(0xFF18733B), size: 19),
                              SizedBox(width: 7),
                              Text('Email verified successfully', style: TextStyle(color: Color(0xFF18733B), fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 24),
                        ],
                        if (!_verificationSucceeded) ...[
                          _field('Full name', _name, 'Enter your name', Icons.person_outline_rounded, action: TextInputAction.next, hint: AutofillHints.name, validator: (value) => value == null || value.trim().length < 2 ? 'Enter your full name' : null),
                          const SizedBox(height: 17),
                          _field('Email address', _email, 'Enter your email', Icons.mail_outline_rounded, action: TextInputAction.done, hint: AutofillHints.email, email: true, submitted: (_) => _submit(), validator: (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value?.trim() ?? '') ? null : 'Enter a valid email address'),
                        ] else ...[
                          _field('Password', _password, 'Create a password', Icons.lock_outline_rounded, action: TextInputAction.next, hint: AutofillHints.newPassword, hidden: _hidePassword, toggle: () => setState(() => _hidePassword = !_hidePassword), validator: (value) => value != null && value.length >= 6 ? null : 'Use at least 6 characters'),
                          const SizedBox(height: 17),
                          _field('Confirm password', _confirmation, 'Enter your password again', Icons.lock_outline_rounded, action: TextInputAction.done, hint: AutofillHints.newPassword, hidden: _hideConfirmation, toggle: () => setState(() => _hideConfirmation = !_hideConfirmation), submitted: (_) => _submit(), validator: (value) => value == _password.text ? null : 'Passwords do not match'),
                        ],
                        const SizedBox(height: 26),
                        BlocBuilder<AuthBloc, AuthState>(
                          builder: (context, state) {
                            final isLoading = state is AuthLoading || _isFinishingPassword;
                            return SizedBox(
                            height: 54,
                            child: FilledButton(
                              onPressed: isLoading ? null : _submit,
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF18733B), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                              child: isLoading
                                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                  : Text(_verificationSucceeded ? 'Finish and sign in' : 'Verify email', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                          );
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(_verificationSucceeded ? 'Your password is never shown in the verification email.' : 'We’ll email a verification link before you choose a password.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6D816F), fontSize: 12)),
                        const SizedBox(height: 14),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Text('Already have an account?', style: TextStyle(color: Color(0xFF637366))),
                          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Sign in')),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String placeholder, IconData icon, {required TextInputAction action, required String hint, required String? Function(String?) validator, bool email = false, bool hidden = false, VoidCallback? toggle, ValueChanged<String>? submitted}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(color: Color(0xFF284C36), fontSize: 13, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    TextFormField(controller: controller, textInputAction: action, keyboardType: email ? TextInputType.emailAddress : TextInputType.text, autofillHints: [hint], obscureText: hidden, onFieldSubmitted: submitted, validator: validator, decoration: _decoration(placeholder, icon, hidden: toggle != null, obscure: hidden, onToggle: toggle)),
  ]);

  InputDecoration _decoration(String hint, IconData icon, {bool hidden = false, bool obscure = false, VoidCallback? onToggle}) => InputDecoration(
    hintText: hint, hintStyle: const TextStyle(color: Color(0xFF93A097), fontSize: 14), prefixIcon: Icon(icon, color: const Color(0xFF6D816F), size: 21),
    suffixIcon: hidden ? IconButton(onPressed: onToggle, tooltip: obscure ? 'Show password' : 'Hide password', icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined)) : null,
    filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 16), border: _border(const Color(0xFFDCE5DA)), enabledBorder: _border(const Color(0xFFDCE5DA)), focusedBorder: _border(const Color(0xFF18733B), width: 1.6),
  );

  OutlineInputBorder _border(Color color, {double width = 1}) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));
}

class _VerificationWaiting extends StatelessWidget {
  const _VerificationWaiting({required this.email, required this.onCheckNow, required this.onResend, required this.isVerified});

  final String email;
  final Future<void> Function() onCheckNow;
  final Future<void> Function() onResend;
  final bool isVerified;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const SizedBox(height: 78),
      Container(
        width: 88,
        height: 88,
        decoration: const BoxDecoration(color: Color(0xFFE0F1E4), shape: BoxShape.circle),
        child: Icon(isVerified ? Icons.verified_rounded : Icons.mark_email_unread_outlined, color: const Color(0xFF18733B), size: 42),
      ),
      const SizedBox(height: 24),
      Text(isVerified ? 'Email verified successfully!' : 'Check your inbox', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF174C32), fontSize: 27, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Text(isVerified ? 'Taking you to your farm dashboard…' : 'We sent a verification link to\n$email', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6D816F), fontSize: 14, height: 1.5)),
      const SizedBox(height: 18),
      Text(isVerified ? 'Welcome to Growth.' : 'Once you open the link, we’ll sign you in automatically.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF284C36), fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 28),
      SizedBox(
        width: double.infinity,
        height: 52,
        child: isVerified ? const Center(child: CircularProgressIndicator(color: Color(0xFF18733B))) : OutlinedButton.icon(onPressed: onCheckNow, icon: const Icon(Icons.refresh_rounded), label: const Text('I’ve verified my email'), style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF18733B), side: const BorderSide(color: Color(0xFF18733B)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
      ),
      if (!isVerified)
        TextButton.icon(
          onPressed: onResend,
          icon: const Icon(Icons.send_outlined, size: 18),
          label: const Text('Resend verification link'),
        ),
    ],
  );
}

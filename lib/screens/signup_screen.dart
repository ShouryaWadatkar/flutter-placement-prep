import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/validators.dart';
import '../state/app_state.dart';
import 'package:provider/provider.dart';
import 'login_screen.dart';
import 'profile_setup_screen.dart';
import 'role_home.dart';
import '../core/config.dart';
import '../data/cloud.dart';
import '../models/campus.dart';

class SignUpScreen extends StatefulWidget {
  final UserRole role;
  const SignUpScreen({super.key, this.role = UserRole.student});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _code = TextEditingController();
  String? _nameError, _emailError, _passwordError, _confirmError, _codeError;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _nameError = Validators.name(_name.text);
      _emailError = Validators.email(_email.text);
      _passwordError = Validators.password(_password.text);
      _confirmError = Validators.confirm(_confirm.text, _password.text);
      // Device-only mode has no admin to approve staff, so it keeps the codes.
      final code = Cloud.instance == null
          ? AccessCodes.forRole(widget.role)
          : null;
      _codeError = code == null || _code.text.trim() == code
          ? null
          : 'Wrong access code for ${widget.role.label}';
    });
    if ([
      _nameError,
      _emailError,
      _passwordError,
      _confirmError,
      _codeError,
    ].any((e) => e != null)) {
      return;
    }
    setState(() => _busy = true);
    final state = context.read<AppState>();
    final error = await state.signUp(
      name: _name.text,
      email: _email.text,
      role: widget.role,
      password: _password.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (!state.isLoggedIn) {
      // Firebase: the account waits for the email link.
      await _showVerifyDialog();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        // Students fill in their academic profile; staff go straight to their app.
        builder: (_) => widget.role == UserRole.student
            ? const ProfileSetupScreen()
            : homeForRole(widget.role),
      ),
      (_) => false,
    );
  }

  Future<void> _showVerifyDialog() => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      icon: const Icon(
        Icons.mark_email_read_outlined,
        color: AppColors.primary,
        size: 40,
      ),
      title: Text(
        'Check your email',
        style: GoogleFonts.inter(fontWeight: FontWeight.w800),
      ),
      content: Text(
        'We sent a verification link to ${_email.text.trim()}. '
        'Open it (check spam too), then log in.'
        '${widget.role == UserRole.student ? '' : '\n\nAfter that, an admin needs to approve your ${widget.role.label} access.'}',
        style: GoogleFonts.inter(
          fontSize: 14,
          height: 1.5,
          color: AppColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Go to log in'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Center(child: const AppLogoIcon(size: 52)),
              const SizedBox(height: 20),
              Text(
                'Create your account',
                style: GoogleFonts.inter(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.role == UserRole.student
                    ? 'Start preparing for your placement journey.'
                    : Cloud.instance == null
                    ? 'Signing up as ${widget.role.label}.'
                    : 'Signing up as ${widget.role.label}. An admin approves staff accounts.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 28),
              AppTextField(
                label: 'Full Name',
                hint: 'Alex Johnson',
                controller: _name,
                errorText: _nameError,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Email Address',
                hint: 'alex@university.edu',
                keyboardType: TextInputType.emailAddress,
                controller: _email,
                errorText: _emailError,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Password',
                hint: 'Create password (min. 8 characters)',
                obscure: true,
                controller: _password,
                errorText: _passwordError,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Confirm Password',
                hint: 'Re-enter password',
                obscure: true,
                controller: _confirm,
                errorText: _confirmError,
              ),
              if (widget.role != UserRole.student &&
                  Cloud.instance == null) ...[
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Access Code',
                  hint: 'Given by your institution',
                  controller: _code,
                  errorText: _codeError,
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Create Account',
                loading: _busy,
                onTap: _create,
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Already have an account? ",
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    child: Text(
                      'Log In',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

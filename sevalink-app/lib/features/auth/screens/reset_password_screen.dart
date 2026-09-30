import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../widgets/auth_button.dart';
import '../widgets/auth_text_field.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  final String email;
  const ResetPasswordScreen({super.key, required this.email});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  Timer? _timer;
  int _secondsRemaining = 60;
  bool _canResend = false;
  bool _isPinVerified = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _passwordController.addListener(_onPasswordChanged);
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _secondsRemaining = 60;
      _canResend = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        setState(() => _canResend = true);
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _timer?.cancel();
    _pinController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleResend() async {
    if (!_canResend) return;
    try {
      await ref.read(authRepositoryProvider).forgotPassword(widget.email);
      _startTimer();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN resent successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: context.sevaColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _handleReset() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_isPinVerified) {
      if (_pinController.text.trim().length == 6) {
        setState(() => _isPinVerified = true);
      }
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Passwords do not match'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ref.read(authRepositoryProvider).resetPassword(
            _pinController.text.trim(),
            _passwordController.text,
          );
      if (mounted) {
        context.go('/auth/reset-success');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: context.sevaColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final targetEmail =
        widget.email.isNotEmpty ? widget.email : 'your email address';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bodyBg,
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SevaCanopyHeader(
                showBack: true,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/auth/forgot-password');
                  }
                },
                greeting: 'Reset password',
                subtitle: 'Enter the 6-digit PIN sent to $targetEmail.',
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: SevaCard(
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthTextField(
                            label: '6-digit PIN',
                            hint: 'Enter PIN',
                            prefixIcon: LucideIcons.key,
                            controller: _pinController,
                            keyboardType: TextInputType.number,
                            validator: (value) =>
                                value == null || value.trim().length != 6
                                    ? 'Must be 6 digits'
                                    : null,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _canResend ? _handleResend : null,
                              child: Text(
                                _canResend
                                    ? 'Resend PIN'
                                    : 'Resend in ${_secondsRemaining}s',
                                style: TextStyle(
                                  color: _canResend ? c.accent : c.textMuted,
                                  fontWeight: _canResend
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ),
                          ),
                          if (_isPinVerified) ...[
                            const SizedBox(height: 8),
                            AuthTextField(
                              label: 'New password',
                              hint: 'Enter new password',
                              prefixIcon: LucideIcons.lock,
                              controller: _passwordController,
                              isPassword: _obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? LucideIcons.eyeOff
                                      : LucideIcons.eye,
                                  color: c.textSecondary,
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Required';
                                }
                                if (value.length < 8 ||
                                    !value.contains(RegExp(r'[A-Z]')) ||
                                    !value.contains(RegExp(r'[a-z]')) ||
                                    !value.contains(RegExp(r'[0-9]')) ||
                                    !value.contains(
                                      RegExp(r'[!@#$%^&*(),.?":{}|<>]'),
                                    )) {
                                  return 'Password does not meet criteria';
                                }
                                return null;
                              },
                            ),
                            _buildPasswordValidationGuide(),
                            AuthTextField(
                              label: 'Confirm new password',
                              hint: 'Re-enter new password',
                              prefixIcon: LucideIcons.lock,
                              controller: _confirmPasswordController,
                              isPassword: _obscureConfirmPassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword
                                      ? LucideIcons.eyeOff
                                      : LucideIcons.eye,
                                  color: c.textSecondary,
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                      ? 'Required'
                                      : null,
                            ),
                            const SizedBox(height: 22),
                          ] else
                            const SizedBox(height: 12),
                          AuthButton(
                            text: _isPinVerified
                                ? 'Update password'
                                : 'Verify PIN',
                            isLoading: _isLoading,
                            onPressed: _handleReset,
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
    );
  }

  void _onPasswordChanged() {
    setState(() {});
  }

  Widget _buildPasswordValidationGuide() {
    final c = context.sevaColors;
    final password = _passwordController.text;
    final hasMinLength = password.length >= 8;
    final hasUppercase = password.contains(RegExp(r'[A-Z]'));
    final hasLowercase = password.contains(RegExp(r'[a-z]'));
    final hasDigits = password.contains(RegExp(r'[0-9]'));
    final hasSpecialChar = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));

    Widget buildValidationRow(String text, bool isMet) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              isMet ? LucideIcons.checkCircle2 : LucideIcons.circle,
              color: isMet ? c.positive : c.textMuted,
              size: 14,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: isMet ? c.positive : c.textSecondary,
                  fontSize: 12,
                  fontWeight: isMet ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildValidationRow('At least 8 characters', hasMinLength),
          buildValidationRow('Contains an uppercase letter (A-Z)', hasUppercase),
          buildValidationRow('Contains a lowercase letter (a-z)', hasLowercase),
          buildValidationRow('Contains a number (0-9)', hasDigits),
          buildValidationRow('Contains a symbol (!@#\$%...)', hasSpecialChar),
        ],
      ),
    );
  }
}

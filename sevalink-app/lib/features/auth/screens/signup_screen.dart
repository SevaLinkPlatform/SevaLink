import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../data/models/auth_models.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../widgets/auth_button.dart';
import '../widgets/auth_text_field.dart';

class SignupScreen extends ConsumerStatefulWidget {
  final String role;
  const SignupScreen({super.key, required this.role});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _birthdayController = TextEditingController();
  bool _obscurePassword = true;
  bool _agreedToTerms = false;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _birthdayController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final c = context.sevaColors;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: c.accent,
                  onPrimary: Colors.white,
                  onSurface: c.textPrimary,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _birthdayController.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _handleSignup() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please agree to the Terms of Service')),
      );
      return;
    }
    final success = await ref.read(authProvider.notifier).register(
          RegisterRequest(
            fullName: _nameController.text.trim(),
            email: _emailController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            password: _passwordController.text,
            role: widget.role,
            birthday: _birthdayController.text,
          ),
        );
    if (success && mounted) {
      context.go('/check-auth');
    } else if (mounted) {
      final error = ref.read(authProvider).error ?? 'Registration failed';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final c = context.sevaColors;
    final isClient = widget.role.toUpperCase() == 'CLIENT';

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
                    context.go('/auth/role-selection');
                  }
                },
                greeting: 'Create your account',
                subtitle: isClient
                    ? 'Book verified specialists for jobs around your home.'
                    : 'Join SevaLink as a verified specialist.',
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SevaCard(
                        padding: const EdgeInsets.all(18),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  SevaStatusBadge(
                                    label: isClient ? 'Client' : 'Specialist',
                                    tone: isClient
                                        ? SevaStatusTone.accent
                                        : SevaStatusTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                label: 'Full name',
                                hint: 'Enter your full name',
                                prefixIcon: LucideIcons.user,
                                controller: _nameController,
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                        ? 'Required'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                label: 'Email address',
                                hint: 'Enter your email',
                                prefixIcon: LucideIcons.mail,
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) =>
                                    value == null || !value.contains('@')
                                        ? 'Invalid email'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                label: 'Phone number',
                                hint: 'Enter your phone number',
                                prefixIcon: LucideIcons.phone,
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                        ? 'Required'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                label: 'Birthday',
                                hint: 'YYYY-MM-DD',
                                prefixIcon: LucideIcons.calendar,
                                controller: _birthdayController,
                                readOnly: true,
                                onTap: () => _selectDate(context),
                                validator: (value) =>
                                    value == null || value.isEmpty
                                        ? 'Required'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                label: 'Password',
                                hint: 'Create a password',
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
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: 24,
                                    width: 24,
                                    child: Checkbox(
                                      value: _agreedToTerms,
                                      activeColor: c.accent,
                                      onChanged: (value) => setState(
                                        () => _agreedToTerms = value ?? false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        style: TextStyle(
                                          color: c.textSecondary,
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                        children: [
                                          const TextSpan(text: 'I agree to the '),
                                          TextSpan(
                                            text: 'Terms of Service',
                                            style: TextStyle(
                                              color: c.accent,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const TextSpan(text: ' and '),
                                          TextSpan(
                                            text: 'Privacy Policy',
                                            style: TextStyle(
                                              color: c.accent,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              AuthButton(
                                text: 'Create account',
                                isLoading: authState.isLoading,
                                onPressed: _handleSignup,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SevaCard(
                        color: c.surface2,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Already have an account?',
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textSecondary,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.push('/auth/login'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'Sign in',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: c.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

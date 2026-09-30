import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../widgets/auth_button.dart';

class EmailVerificationSentScreen extends StatelessWidget {
  const EmailVerificationSentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bodyBg,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SevaCanopyHeader(
              greeting: 'Verify your email',
              subtitle: 'One quick step before signing in to SevaLink.',
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: SevaCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.mail,
                              color: c.accent,
                              size: 34,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Check your inbox',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'We sent a verification link to your email address. Open the link in your inbox to activate your account.',
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                            height: 1.45,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        AuthButton(
                          text: 'Go to sign in',
                          onPressed: () => context.go('/auth/login'),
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
    );
  }
}

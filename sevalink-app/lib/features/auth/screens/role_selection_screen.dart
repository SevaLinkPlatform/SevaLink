import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../shared/widgets/seva_widgets.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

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
              greeting: 'Get started with SevaLink',
              subtitle:
                  'Choose how you want to connect with verified specialists.',
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RoleChoiceCard(
                        badgeLabel: 'Client',
                        badgeTone: SevaStatusTone.accent,
                        title: 'Book verified specialists',
                        subtitle:
                            'Post a job, compare transparent quotes, and hire trusted local help.',
                        assetPath: 'assets/illustrations/role_customer.svg',
                        onTap: () => context.push('/auth/signup?role=CLIENT'),
                      ),
                      const SizedBox(height: 14),
                      _RoleChoiceCard(
                        badgeLabel: 'Specialist',
                        badgeTone: SevaStatusTone.info,
                        title: 'Offer your services',
                        subtitle:
                            'Browse nearby requests, send fair quotes, and build your reputation.',
                        assetPath: 'assets/illustrations/role_specialist.svg',
                        onTap: () => context.push('/auth/signup?role=WORKER'),
                      ),
                      const SizedBox(height: 28),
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
                      const SizedBox(height: 16),
                      Text(
                        'By continuing, you agree to our Terms of Service and Privacy Policy.',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textMuted,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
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

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.badgeLabel,
    required this.badgeTone,
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.onTap,
  });

  final String badgeLabel;
  final SevaStatusTone badgeTone;
  final String title;
  final String subtitle;
  final String assetPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    return SevaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              border: Border.all(color: c.border, width: 1),
            ),
            child: SevaIllustration(
              assetPath: assetPath,
              width: 60,
              height: 60,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SevaStatusBadge(
                  label: badgeLabel,
                  tone: badgeTone,
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: c.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            LucideIcons.chevronRight,
            size: 18,
            color: c.textMuted,
          ),
        ],
      ),
    );
  }
}

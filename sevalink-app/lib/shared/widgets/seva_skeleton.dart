import 'package:flutter/material.dart';
import '../../core/themes/app_theme.dart';

/// Calm neutral loading placeholder (no pulsing/shimmer slop).
class SevaSkeleton extends StatelessWidget {
  const SevaSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.radius = AppTheme.radiusTag,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SevaEmptyState extends StatelessWidget {
  const SevaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.cardBg2,
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                border: Border.all(color: c.border),
              ),
              child: Icon(icon, size: 22, color: c.textMuted),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (message != null && message!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(140, 40),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/themes/app_theme.dart';
import 'seva_tap_scale.dart';

/// Dark #1C1917 architectural blueprint-grid canopy header with optional
/// location pill, notification bell badge, trailing action, and overlapping bottom slot.
class SevaCanopyHeader extends StatelessWidget {
  const SevaCanopyHeader({
    super.key,
    required this.greeting,
    this.subtitle,
    this.locationLabel,
    this.onLocationTap,
    this.notificationCount = 0,
    this.onNotificationTap,
    this.trailingAction,
    this.headerExtra,
    this.overlappingBottom,
    this.showBack = false,
    this.onBack,
  });

  final String greeting;
  final String? subtitle;
  final String? locationLabel;
  final VoidCallback? onLocationTap;
  final int notificationCount;
  final VoidCallback? onNotificationTap;
  final Widget? trailingAction;
  final Widget? headerExtra;
  final Widget? overlappingBottom;
  final bool showBack;
  final VoidCallback? onBack;

  static const Color _canopyTextPrimary = Color(0xFFFAF8F5);
  static const Color _canopyTextMuted = Color(0xFFCFC7BA);
  static const Color _canopySurface = Color(0xFF2B2623);
  static const Color _canopyBorder = Color(0xFF3A332F);

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final hasOverlap = overlappingBottom != null;

    return Stack(
      children: [
        Positioned.fill(
          bottom: hasOverlap ? 24 : 0,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(20),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.canopyBg),
              child: const CustomPaint(
                painter: _BlueprintGridPainter(),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  14,
                  16,
                  hasOverlap ? 14 : 18,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showBack) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          button: true,
                          label: 'Back',
                          child: Tooltip(
                            message: 'Back',
                            child: SevaTapScale(
                              onTap: onBack ?? () => Navigator.of(context).maybePop(),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: _canopySurface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _canopyBorder,
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.arrowLeft,
                                  size: 18,
                                  color: _canopyTextPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                greeting,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _canopyTextPrimary,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  height: 1.2,
                                ),
                              ),
                              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _canopyTextMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (trailingAction != null) ...[
                          const SizedBox(width: 8),
                          trailingAction!,
                        ],
                        if (onNotificationTap != null) ...[
                          const SizedBox(width: 8),
                          _NotificationBellButton(
                            count: notificationCount,
                            accent: c.accent,
                            onTap: onNotificationTap!,
                          ),
                        ],
                      ],
                    ),
                    if (headerExtra != null) ...[
                      const SizedBox(height: 10),
                      headerExtra!,
                    ],
                    if (locationLabel != null && locationLabel!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _LocationSelectorPill(
                        label: locationLabel!.trim(),
                        copper: c.copper,
                        onTap: onLocationTap,
                      ),
                    ],
                  ],
                ),
              ),
              if (hasOverlap)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: overlappingBottom!,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LocationSelectorPill extends StatelessWidget {
  const _LocationSelectorPill({
    required this.label,
    required this.copper,
    this.onTap,
  });

  final String label;
  final Color copper;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: SevaCanopyHeader._canopySurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SevaCanopyHeader._canopyBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.mapPin, size: 14, color: copper),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SevaCanopyHeader._canopyTextPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            const Icon(
              LucideIcons.chevronDown,
              size: 14,
              color: SevaCanopyHeader._canopyTextMuted,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return pill;
    return Semantics(
      button: true,
      label: 'Change location, currently $label',
      child: Tooltip(
        message: 'Change location',
        child: SevaTapScale(onTap: onTap, child: pill),
      ),
    );
  }
}

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.count,
    required this.accent,
    required this.onTap,
  });

  final int count;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count > 0
          ? 'Notifications, $count unread'
          : 'Notifications',
      child: Tooltip(
        message: 'Notifications',
        child: SevaTapScale(
          onTap: onTap,
          child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: SevaCanopyHeader._canopySurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SevaCanopyHeader._canopyBorder,
                width: 1,
              ),
            ),
            child: const Icon(
              LucideIcons.bell,
              size: 18,
              color: SevaCanopyHeader._canopyTextPrimary,
            ),
          ),
          if (count > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 16),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: SevaCanopyHeader._canopySurface,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabularFigures,
                    height: 1.1,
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
}

class _BlueprintGridPainter extends CustomPainter {
  const _BlueprintGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 24.0;
    final linePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.045)
      ..strokeWidth = 1;

    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

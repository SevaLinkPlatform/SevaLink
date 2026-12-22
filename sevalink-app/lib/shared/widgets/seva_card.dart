import 'package:flutter/material.dart';
import '../../core/themes/app_theme.dart';
import 'seva_tap_scale.dart';

/// Unified surface card with 14px radius and 1px warm-stone hairline.
class SevaCard extends StatelessWidget {
  const SevaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = AppTheme.radiusCard,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.cardBg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border, width: 1),
      ),
      child: child,
    );

    if (onTap == null) return box;
    return SevaTapScale(onTap: onTap, child: box);
  }
}

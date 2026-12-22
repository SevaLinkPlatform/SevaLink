import 'package:flutter/material.dart';
import '../../core/themes/app_theme.dart';
import '../../core/themes/seva_motion.dart';
import 'seva_tap_scale.dart';

enum SevaButtonVariant { primary, secondary, ghost, danger }

class SevaButton extends StatelessWidget {
  const SevaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SevaButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.fullWidth = true,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final SevaButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool fullWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final enabled = onPressed != null && !loading;

    final (Color bg, Color fg, Color? border) = switch (variant) {
      SevaButtonVariant.primary => (c.accent, Colors.white, null),
      SevaButtonVariant.secondary => (c.cardBg2, c.textPrimary, c.border),
      SevaButtonVariant.ghost => (Colors.transparent, c.textSecondary, null),
      SevaButtonVariant.danger => (c.danger, Colors.white, null),
    };

    return SevaTapScale(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: SevaMotion.fast,
        opacity: enabled ? 1.0 : 0.55,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          width: fullWidth ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            border: border != null ? Border.all(color: border, width: 1) : null,
          ),
          child: Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fg,
                  ),
                )
              else ...[
                if (icon != null) ...[
                  Icon(icon, size: 18, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

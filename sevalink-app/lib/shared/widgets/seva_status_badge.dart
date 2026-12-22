import 'package:flutter/material.dart';
import '../../core/themes/app_theme.dart';

enum SevaStatusTone { positive, warning, danger, info, neutral, accent }

/// Compact 6px-radius semantic status badge with no glow or uppercase tracking.
class SevaStatusBadge extends StatelessWidget {
  const SevaStatusBadge({
    super.key,
    required this.label,
    this.tone = SevaStatusTone.neutral,
    this.icon,
  });

  factory SevaStatusBadge.fromStatus(String status, {IconData? icon}) {
    final upper = status.toUpperCase().replaceAll(' ', '_');
    final tone = switch (upper) {
      'VERIFIED' || 'COMPLETED' || 'ACCEPTED' || 'ACTIVE' || 'PAID' =>
        SevaStatusTone.positive,
      'PENDING' || 'ASSIGNED' || 'IN_PROGRESS' || 'WORKER_EN_ROUTE' =>
        SevaStatusTone.warning,
      'REJECTED' || 'CANCELLED' || 'BLOCKED' || 'URGENT' =>
        SevaStatusTone.danger,
      'OPEN' => SevaStatusTone.info,
      _ => SevaStatusTone.neutral,
    };
    final formatted = status.isEmpty
        ? 'Unknown'
        : '${status[0].toUpperCase()}${status.substring(1).toLowerCase().replaceAll('_', ' ')}';
    return SevaStatusBadge(label: formatted, tone: tone, icon: icon);
  }

  final String label;
  final SevaStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final (Color fg, Color bg) = switch (tone) {
      SevaStatusTone.positive => (c.positive, c.positiveBg),
      SevaStatusTone.warning => (c.warning, c.warningBg),
      SevaStatusTone.danger => (c.danger, c.dangerBg),
      SevaStatusTone.info => (c.info, c.infoBg),
      SevaStatusTone.accent => (c.accent, c.accentSoft),
      SevaStatusTone.neutral => (c.textSecondary, c.cardBg2),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

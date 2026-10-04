import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/themes/app_theme.dart';
import '../../core/themes/seva_motion.dart';

class SevaNavItem {
  const SevaNavItem({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final int badgeCount;
}

/// Concentric floating capsule bottom navigation bar for Client and Worker apps.
class SevaBottomNavBar extends StatelessWidget {
  const SevaBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  factory SevaBottomNavBar.client({
    required int currentIndex,
    required ValueChanged<int> onTap,
    int unreadChat = 0,
  }) {
    return SevaBottomNavBar(
      currentIndex: currentIndex,
      onTap: onTap,
      items: [
        const SevaNavItem(label: 'Home', icon: LucideIcons.home),
        const SevaNavItem(label: 'Jobs', icon: LucideIcons.briefcase),
        SevaNavItem(
          label: 'Chat',
          icon: LucideIcons.messageSquare,
          badgeCount: unreadChat,
        ),
        const SevaNavItem(label: 'Profile', icon: LucideIcons.user),
      ],
    );
  }

  factory SevaBottomNavBar.worker({
    required int currentIndex,
    required ValueChanged<int> onTap,
    int unreadChat = 0,
  }) {
    return SevaBottomNavBar(
      currentIndex: currentIndex,
      onTap: onTap,
      items: [
        const SevaNavItem(label: 'Feed', icon: LucideIcons.compass),
        const SevaNavItem(label: 'My jobs', icon: LucideIcons.briefcase),
        SevaNavItem(
          label: 'Chat',
          icon: LucideIcons.messageSquare,
          badgeCount: unreadChat,
        ),
        const SevaNavItem(label: 'Profile', icon: LucideIcons.user),
      ],
    );
  }

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<SevaNavItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final count = items.length;
    final safeIndex = count == 0 ? 0 : currentIndex.clamp(0, count - 1);
    final alignmentX = count <= 1 ? 0.0 : -1.0 + (2.0 * safeIndex) / (count - 1);

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        padding: const EdgeInsets.all(6),
        decoration: ShapeDecoration(
          color: c.cardBg,
          shape: StadiumBorder(
            side: BorderSide(color: c.border, width: 1),
          ),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? 0.28 : 0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (count > 0)
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: Alignment(alignmentX, 0),
                  duration: SevaMotion.medium,
                  curve: SevaMotion.easeOut,
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: c.accentSoft,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
            Row(
              mainAxisSize: MainAxisSize.max,
              children: List.generate(count, (index) {
                final item = items[index];
                final selected = index == safeIndex;
                final color = selected ? c.accent : c.textMuted;

                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: item.badgeCount > 0
                        ? '${item.label}, ${item.badgeCount} unread'
                        : item.label,
                    child: Tooltip(
                      message: item.label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onTap(index);
                        },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(item.icon, size: 19, color: color),
                              if (item.badgeCount > 0)
                                Positioned(
                                  right: -9,
                                  top: -5,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.badgeCount > 9
                                          ? '9+'
                                          : '${item.badgeCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: AppTheme.tabularFigures,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

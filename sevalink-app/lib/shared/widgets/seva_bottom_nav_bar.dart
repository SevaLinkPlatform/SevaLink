import 'package:flutter/material.dart';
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

/// Shared bottom navigation bar for both Client and Worker apps.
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
        SevaNavItem(label: 'Chat', icon: LucideIcons.messageSquare, badgeCount: unreadChat),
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
        SevaNavItem(label: 'Chat', icon: LucideIcons.messageSquare, badgeCount: unreadChat),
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
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == currentIndex;
              final color = selected ? c.accent : c.textMuted;

              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  splashColor: c.accentSoft,
                  highlightColor: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: SevaMotion.fast,
                        curve: SevaMotion.easeOut,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: selected ? c.accentSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(item.icon, size: 20, color: color),
                            if (item.badgeCount > 0)
                              Positioned(
                                right: -8,
                                top: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    item.badgeCount > 9 ? '9+' : '${item.badgeCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
      ),
    );
  }
}

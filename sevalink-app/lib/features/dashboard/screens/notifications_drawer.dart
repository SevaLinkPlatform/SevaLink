import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../data/models/notification_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class NotificationsDrawer extends ConsumerWidget {
  const NotificationsDrawer({super.key});

  void _handleNotificationTap(
    BuildContext context,
    WidgetRef ref,
    NotificationModel notif,
  ) {
    ref.read(notificationProvider.notifier).markAsRead(notif.id);
    Navigator.pop(context);

    final isClient = ref.read(authProvider).user?.role == 'CLIENT';
    final titleLower = notif.title.toLowerCase();

    if (titleLower.contains('message') || titleLower.contains('msg')) {
      final String partnerName = notif.title
          .replaceFirst(RegExp(r'New Message from ', caseSensitive: false), '')
          .trim();

      final conversationsAsync = ref.read(conversationsProvider);
      int? partnerId;
      if (conversationsAsync is AsyncData) {
        final conversations = conversationsAsync.value;
        if (conversations != null) {
          for (final conv in conversations) {
            if (conv.partnerName.trim().toLowerCase() ==
                partnerName.toLowerCase()) {
              partnerId = conv.partnerId;
              break;
            }
          }
        }
      }

      if (isClient) {
        if (partnerId != null) {
          context.push('/client/chat/$partnerId', extra: {'name': partnerName});
        } else {
          context.push('/client/chat');
        }
      } else {
        if (partnerId != null) {
          context.push('/worker/chat/$partnerId', extra: {'name': partnerName});
        } else {
          context.push('/worker/chat');
        }
      }
    } else if (notif.relatedJobId != null) {
      final jobId = notif.relatedJobId!;
      if (isClient) {
        if (titleLower.contains('quote') && titleLower.contains('received')) {
          context.push(
            '/client/jobs/$jobId/quotes',
            extra: <String, dynamic>{},
          );
        } else {
          context.push('/client/jobs/$jobId/timeline');
        }
      } else {
        context.push('/worker/jobs/$jobId/timeline');
      }
    } else {
      if (isClient) {
        context.go('/client/home');
      } else {
        context.go('/worker/home');
      }
    }
  }

  String _formatRelativeTime(String iso) {
    if (iso.trim().isEmpty) return '';
    try {
      final dt = DateTime.parse(iso);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${(diff.inDays / 7).floor()}w ago';
    } catch (_) {
      return '';
    }
  }

  (IconData, Color, Color) _styleForNotification(
    SevaLinkColors c,
    NotificationModel notif,
  ) {
    final lower = notif.title.toLowerCase();
    if (lower.contains('message') || lower.contains('msg')) {
      return (LucideIcons.messageSquare, c.info, c.infoBg);
    }
    if (lower.contains('quote')) {
      return (LucideIcons.fileText, c.accent, c.accentSoft);
    }
    if (lower.contains('route') ||
        lower.contains('way') ||
        lower.contains('arrived') ||
        lower.contains('completed') ||
        lower.contains('accepted') ||
        lower.contains('approved')) {
      return (LucideIcons.checkCircle2, c.positive, c.positiveBg);
    }
    if (lower.contains('declined') ||
        lower.contains('cancelled') ||
        lower.contains('canceled') ||
        lower.contains('rejected')) {
      return (LucideIcons.alertCircle, c.danger, c.dangerBg);
    }
    return (
      LucideIcons.bell,
      notif.isRead ? c.textMuted : c.accent,
      notif.isRead ? c.cardBg2 : c.accentSoft,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final notificationState = ref.watch(notificationProvider);
    final notifications = notificationState.notifications;

    return Drawer(
      backgroundColor: c.bodyBg,
      surfaceTintColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: c.canopyBg,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(18),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Notifications',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFFAF8F5),
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              if (notificationState.unreadCount > 0) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${notificationState.unreadCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            notificationState.unreadCount > 0
                                ? '${notificationState.unreadCount} unread updates'
                                : 'All caught up',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFCFC7BA),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (notifications.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _DrawerActionButton(
                        icon: Icons.done_all,
                        tooltip: 'Mark all as read',
                        onTap: () {
                          ref
                              .read(notificationProvider.notifier)
                              .markAllAsRead();
                        },
                      ),
                      const SizedBox(width: 6),
                      _DrawerActionButton(
                        icon: LucideIcons.trash2,
                        tooltip: 'Clear all',
                        onTap: () {
                          ref.read(notificationProvider.notifier).clearAll();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: notificationState.isLoading && notifications.isEmpty
                ? ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, _) => SevaCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: const [
                          SevaSkeleton(width: 36, height: 36, radius: 18),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SevaSkeleton(width: 130, height: 13),
                                SizedBox(height: 6),
                                SevaSkeleton(width: 180, height: 11),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : notifications.isEmpty
                    ? const SevaEmptyState(
                        icon: LucideIcons.bell,
                        title: 'No notifications yet',
                        message:
                            'Updates on your jobs, quotes, and messages appear here.',
                      )
                    : SafeArea(
                        top: false,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: notifications.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final notif = notifications[index];
                            final (icon, iconFg, iconBg) =
                                _styleForNotification(c, notif);
                            final timeLabel =
                                _formatRelativeTime(notif.createdAt);

                            return SevaCard(
                              onTap: () =>
                                  _handleNotificationTap(context, ref, notif),
                              color: notif.isRead ? c.cardBg : c.surface2,
                              borderColor: notif.isRead
                                  ? c.border
                                  : c.accent.withValues(alpha: 0.35),
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: iconBg,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      icon,
                                      color: iconFg,
                                      size: 17,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                notif.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: notif.isRead
                                                      ? FontWeight.w500
                                                      : FontWeight.w600,
                                                  fontSize: 13.5,
                                                  color: c.textPrimary,
                                                ),
                                              ),
                                            ),
                                            if (!notif.isRead) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                margin: const EdgeInsets.only(
                                                  top: 4,
                                                ),
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: c.accent,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          notif.message,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: c.textSecondary,
                                            height: 1.35,
                                          ),
                                        ),
                                        if (timeLabel.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            timeLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: c.textMuted,
                                              fontFeatures:
                                                  AppTheme.tabularFigures,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _DrawerActionButton extends StatelessWidget {
  const _DrawerActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SevaTapScale(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFF2B2623),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF3A332F),
              width: 1,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: const Color(0xFFFAF8F5),
          ),
        ),
      ),
    );
  }
}

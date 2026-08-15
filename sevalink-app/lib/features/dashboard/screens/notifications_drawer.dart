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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final notificationState = ref.watch(notificationProvider);
    final notifications = notificationState.notifications;

    return Drawer(
      backgroundColor: c.cardBg,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Notifications',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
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
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusTag,
                              ),
                            ),
                            child: Text(
                              '${notificationState.unreadCount}',
                              style: TextStyle(
                                color: c.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (notifications.isNotEmpty) ...[
                        IconButton(
                          icon: Icon(
                            Icons.done_all,
                            color: c.textSecondary,
                            size: 20,
                          ),
                          tooltip: 'Mark all as read',
                          onPressed: () {
                            ref
                                .read(notificationProvider.notifier)
                                .markAllAsRead();
                          },
                        ),
                        IconButton(
                          icon: Icon(
                            LucideIcons.trash2,
                            color: c.textSecondary,
                            size: 18,
                          ),
                          tooltip: 'Clear all',
                          onPressed: () {
                            ref.read(notificationProvider.notifier).clearAll();
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            Expanded(
              child: notificationState.isLoading && notifications.isEmpty
                  ? Center(
                      child: CircularProgressIndicator(color: c.accent),
                    )
                  : notifications.isEmpty
                      ? const SevaEmptyState(
                          icon: LucideIcons.bell,
                          title: 'No notifications yet',
                          message: 'Updates on your jobs and messages appear here.',
                        )
                      : ListView.builder(
                          itemCount: notifications.length,
                          itemBuilder: (context, index) {
                            final notif = notifications[index];
                            return InkWell(
                              onTap: () =>
                                  _handleNotificationTap(context, ref, notif),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: notif.isRead
                                      ? Colors.transparent
                                      : c.accentSoft.withValues(alpha: 0.6),
                                  border: Border(
                                    bottom: BorderSide(color: c.divider),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: notif.isRead
                                            ? c.cardBg2
                                            : c.accentSoft,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: c.border,
                                          width: 1,
                                        ),
                                      ),
                                      child: Icon(
                                        LucideIcons.bell,
                                        color: notif.isRead
                                            ? c.textMuted
                                            : c.accent,
                                        size: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            notif.title,
                                            style: TextStyle(
                                              fontWeight: notif.isRead
                                                  ? FontWeight.w500
                                                  : FontWeight.w600,
                                              fontSize: 14,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            notif.message,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: c.textSecondary,
                                              height: 1.35,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

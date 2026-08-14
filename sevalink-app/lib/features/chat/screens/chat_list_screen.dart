import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../data/models/chat_message.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  final bool showBottomNav;
  const ChatListScreen({super.key, this.showBottomNav = true});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  final int _currentNavIndex = 2;

  void _onNavTapped(int index) {
    if (index == _currentNavIndex) return;
    switch (index) {
      case 0:
        context.go('/client/home');
        break;
      case 1:
        context.go('/client/jobs');
        break;
      case 2:
        break;
      case 3:
        context.go('/client/profile');
        break;
    }
  }

  String _timeAgo(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      final diff = DateTime.now().difference(date);
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${(diff.inDays / 7).floor()}w ago';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final conversationsAsync = ref.watch(conversationsProvider);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Messages',
        showBack: widget.showBottomNav,
        onBack: () => context.go('/client/home'),
      ),
      body: conversationsAsync.when(
        data: (conversations) => conversations.isEmpty
            ? const SevaEmptyState(
                icon: LucideIcons.messageSquare,
                title: 'No conversations yet',
                message: 'Start chatting with workers on your jobs.',
              )
            : RefreshIndicator(
                color: c.accent,
                onRefresh: () async {
                  ref.invalidate(conversationsProvider);
                },
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: conversations.length,
                  itemBuilder: (context, index) =>
                      _buildConversationTile(c, conversations[index]),
                ),
              ),
        loading: () => Center(
          child: CircularProgressIndicator(color: c.accent),
        ),
        error: (e, _) => SevaEmptyState(
          icon: LucideIcons.alertTriangle,
          title: 'Could not load messages',
          message: e.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(conversationsProvider),
        ),
      ),
      bottomNavigationBar: widget.showBottomNav
          ? SevaBottomNavBar.client(
              currentIndex: _currentNavIndex,
              onTap: _onNavTapped,
            )
          : null,
    );
  }

  Widget _buildConversationTile(
    SevaLinkColors c,
    ChatConversation conversation,
  ) {
    return InkWell(
      onTap: () {
        final isClient = ref.read(authProvider).user?.role == 'CLIENT';
        if (isClient) {
          context.push(
            '/client/chat/${conversation.partnerId}',
            extra: {'name': conversation.partnerName},
          );
        } else {
          context.push(
            '/worker/chat/${conversation.partnerId}',
            extra: {'name': conversation.partnerName},
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: c.cardBg,
          border: Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                SevaAvatar(
                  name: conversation.partnerName,
                  radius: 25,
                ),
                if (conversation.isOnline)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: c.positive,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.cardBg, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          conversation.partnerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _timeAgo(conversation.lastMessageTime),
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${conversation.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/themes/app_theme.dart';
import '../providers/chat_provider.dart';
import '../shared/widgets/seva_widgets.dart';

/// Persistent client tab shell hosting the four primary branches above the
/// concentric floating capsule bottom navigation bar.
class ClientShellScreen extends ConsumerWidget {
  const ClientShellScreen({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final conversationsAsync = ref.watch(conversationsProvider);
    final unreadChat = conversationsAsync.maybeWhen(
      data: (conversations) => conversations.fold<int>(
        0,
        (sum, item) => sum + item.unreadCount,
      ),
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: navigationShell,
      bottomNavigationBar: SevaBottomNavBar.client(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        unreadChat: unreadChat,
      ),
    );
  }
}

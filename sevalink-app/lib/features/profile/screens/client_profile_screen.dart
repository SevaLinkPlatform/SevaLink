import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/client_profile_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class ClientProfileScreen extends ConsumerStatefulWidget {
  const ClientProfileScreen({super.key, this.showBottomNav = true});

  final bool showBottomNav;

  @override
  ConsumerState<ClientProfileScreen> createState() =>
      _ClientProfileScreenState();
}

class _ClientProfileScreenState extends ConsumerState<ClientProfileScreen> {
  final int _currentNavIndex = 3;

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
        context.go('/client/chat');
        break;
      case 3:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final profileState = ref.watch(clientProfileProvider);
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);
    final clientId = authState.user?.id ?? 0;
    final jobStatsAsync = ref.watch(clientJobStatsProvider(clientId));

    String fullName = 'Loading...';
    String email = 'Loading...';
    String phone = 'Not provided';
    String location = 'Not provided';
    const String memberSince = 'Joined recently';
    String? networkImageUrl;

    if (profileState is AsyncData) {
      final profile = profileState.value!;
      fullName = profile.fullName.isNotEmpty
          ? profile.fullName
          : (authState.user?.fullName ?? 'Client');
      email = profile.email.isNotEmpty
          ? profile.email
          : (authState.user?.email ?? 'Not provided');
      phone = profile.phoneNumber.isNotEmpty
          ? profile.phoneNumber
          : (authState.user?.phoneNumber ?? 'Not provided');
      location = profile.location?.isNotEmpty == true
          ? profile.location!
          : (authState.profileExtra.location.isNotEmpty
              ? authState.profileExtra.location
              : 'Not provided');
      networkImageUrl =
          profile.profileImageUrl ?? authState.profileExtra.profileImagePath;
    } else if (authState.user != null) {
      fullName = authState.user!.fullName;
      email = authState.user!.email;
      phone = authState.user!.phoneNumber.isNotEmpty
          ? authState.user!.phoneNumber
          : 'Not provided';
      location = authState.profileExtra.location.isNotEmpty
          ? authState.profileExtra.location
          : 'Not provided';
      networkImageUrl = authState.profileExtra.profileImagePath;
    } else if (profileState is AsyncError) {
      fullName = 'Error loading profile';
      email = 'Unavailable';
    }

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'My profile',
        showBack: true,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/client/home');
          }
        },
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Identity Card
            SevaCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  SevaAvatar(
                    imageUrl: networkImageUrl,
                    name: fullName,
                    radius: 40,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    fullName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Client',
                    style: TextStyle(
                      fontSize: 14,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SevaButton(
                    label: 'Edit profile',
                    icon: Icons.edit_outlined,
                    onPressed: () => context.push('/client/edit-profile'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Contact Details
            SevaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildDetailRow(c, LucideIcons.mail, 'Email', email),
                  Divider(color: c.divider, height: 24),
                  _buildDetailRow(c, LucideIcons.phone, 'Phone', phone),
                  Divider(color: c.divider, height: 24),
                  _buildDetailRow(c, LucideIcons.mapPin, 'Location', location),
                  Divider(color: c.divider, height: 24),
                  _buildDetailRow(
                    c,
                    LucideIcons.calendar,
                    'Member since',
                    memberSince,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Activity
            _buildActivityCard(c, jobStatsAsync),
            const SizedBox(height: 16),

            // Settings (including Dark mode toggle)
            _buildSettingsCard(c, themeMode),
            const SizedBox(height: 28),
          ],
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

  Widget _buildDetailRow(
    SevaLinkColors c,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, color: c.textMuted, size: 18),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActivityCard(
    SevaLinkColors c,
    AsyncValue<Map<String, dynamic>> jobStatsAsync,
  ) {
    return SevaCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Activity',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          jobStatsAsync.when(
            data: (stats) {
              final jobsPosted = stats['total']?.toString() ?? '0';
              final completed = stats['done']?.toString() ?? '0';
              return Row(
                children: [
                  Expanded(child: _buildStatColumn(c, jobsPosted, 'Jobs posted')),
                  Container(width: 1, height: 36, color: c.divider),
                  Expanded(child: _buildStatColumn(c, completed, 'Completed')),
                ],
              );
            },
            loading: () => Center(
              child: CircularProgressIndicator(color: c.accent),
            ),
            error: (_, _) => Text(
              'Error loading stats',
              style: TextStyle(color: c.textMuted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(SevaLinkColors c, String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: c.accent,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: c.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsCard(SevaLinkColors c, ThemeMode themeMode) {
    return SevaCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              'Settings',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ),
          SwitchListTile(
            value: themeMode.isDark,
            onChanged: (_) => ref.read(themeProvider.notifier).toggleTheme(),
            activeThumbColor: c.accent,
            secondary: Icon(
              themeMode.isDark ? LucideIcons.moon : LucideIcons.sun,
              color: c.textSecondary,
              size: 18,
            ),
            title: Text(
              'Dark mode',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
          ),
          Divider(color: c.divider, height: 1),
          _buildSettingsTile(
            c,
            icon: LucideIcons.creditCard,
            title: 'Payment methods',
          ),
          Divider(color: c.divider, height: 1),
          _buildSettingsTile(
            c,
            icon: LucideIcons.bell,
            title: 'Notification settings',
          ),
          Divider(color: c.divider, height: 1),
          _buildSettingsTile(
            c,
            icon: LucideIcons.lock,
            title: 'Privacy and security',
          ),
          Divider(color: c.divider, height: 1),
          _buildSettingsTile(
            c,
            icon: LucideIcons.helpCircle,
            title: 'Help and support',
          ),
          Divider(color: c.divider, height: 1),
          _buildSettingsTile(
            c,
            icon: LucideIcons.logOut,
            title: 'Logout',
            isDestructive: true,
            onTap: () async {
              await ref.read(authProvider.notifier).logout();
              if (!mounted) return;
              context.go('/auth/role-selection');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile(
    SevaLinkColors c, {
    required IconData icon,
    required String title,
    bool isDestructive = false,
    VoidCallback? onTap,
  }) {
    final fg = isDestructive ? c.danger : c.textPrimary;
    return ListTile(
      onTap: onTap ?? () {},
      leading: Icon(
        icon,
        color: isDestructive ? c.danger : c.textSecondary,
        size: 18,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
      trailing: isDestructive
          ? null
          : Icon(LucideIcons.chevronRight, color: c.textMuted, size: 16),
    );
  }
}

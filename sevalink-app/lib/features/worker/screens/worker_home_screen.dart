import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/job.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../chat/screens/chat_list_screen.dart';
import '../../dashboard/screens/notifications_drawer.dart';
import '../../jobs/screens/job_location_picker_screen.dart';
import 'job_details_screen.dart';
import 'my_jobs_screen.dart';
import 'worker_onboarding_screen.dart';
import 'worker_profile_screen.dart';

class WorkerHomeScreen extends ConsumerStatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;

  void _goToTab(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final feedState = ref.watch(workerFeedProvider);
    final stats = feedState.stats;

    final isProfileIncomplete = stats.workerId != null &&
        (stats.categoryId == null ||
            stats.location.isEmpty ||
            stats.hourlyRate.isEmpty);

    if (!feedState.isLoading && feedState.error == null && isProfileIncomplete) {
      return const WorkerOnboardingScreen();
    }

    final conversationsAsync = ref.watch(conversationsProvider);
    final unreadChat = conversationsAsync.maybeWhen(
      data: (conversations) => conversations.fold<int>(
        0,
        (sum, item) => sum + item.unreadCount,
      ),
      orElse: () => 0,
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: c.bodyBg,
      endDrawer: const NotificationsDrawer(),
      body: AnimatedSwitcher(
        duration: SevaMotion.medium,
        switchInCurve: SevaMotion.easeOut,
        switchOutCurve: SevaMotion.easeOut,
        child: KeyedSubtree(
          key: ValueKey(_selectedIndex),
          child: _buildBody(),
        ),
      ),
      bottomNavigationBar: SevaBottomNavBar.worker(
        currentIndex: _selectedIndex,
        onTap: _goToTab,
        unreadChat: unreadChat,
      ),
    );
  }

  Widget _buildBody() {
    final user = ref.watch(authProvider).user;
    final stats = ref.watch(workerFeedProvider).stats;
    final workerName =
        stats.fullName.isNotEmpty ? stats.fullName : (user?.fullName ?? '');
    final unreadNotifications = ref.watch(notificationProvider).unreadCount;

    switch (_selectedIndex) {
      case 0:
        return _HomeContent(
          workerName: workerName,
          notificationCount: unreadNotifications,
          onNotificationTap: () => _scaffoldKey.currentState?.openEndDrawer(),
          onGoToJobs: () => _goToTab(1),
          onGoToProfile: () => _goToTab(3),
        );
      case 1:
        return const MyJobsScreen();
      case 2:
        return const ChatListScreen(showBottomNav: false);
      case 3:
        return const WorkerProfileScreen(showBackButton: false);
      default:
        return _HomeContent(
          workerName: workerName,
          notificationCount: unreadNotifications,
          onNotificationTap: () => _scaffoldKey.currentState?.openEndDrawer(),
          onGoToJobs: () => _goToTab(1),
          onGoToProfile: () => _goToTab(3),
        );
    }
  }
}

class _HomeContent extends ConsumerStatefulWidget {
  const _HomeContent({
    required this.workerName,
    required this.notificationCount,
    required this.onNotificationTap,
    this.onGoToJobs,
    this.onGoToProfile,
  });

  final String workerName;
  final int notificationCount;
  final VoidCallback onNotificationTap;
  final VoidCallback? onGoToJobs;
  final VoidCallback? onGoToProfile;

  @override
  ConsumerState<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends ConsumerState<_HomeContent> {
  bool _togglingAvailability = false;

  String _timeOfDayGreeting(String fullName, {DateTime? now}) {
    final hour = (now ?? DateTime.now()).hour;
    final period = hour < 12
        ? 'morning'
        : (hour < 17 ? 'afternoon' : 'evening');
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      return 'Good $period';
    }
    final firstName = trimmed.split(RegExp(r'\s+')).first;
    return 'Good $period, $firstName';
  }

  Future<void> _pickLocation(WorkerStats stats) async {
    final currentLatLng = (stats.latitude != null && stats.longitude != null)
        ? LatLng(stats.latitude!, stats.longitude!)
        : null;
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => JobLocationPickerScreen(
          initialLocation: currentLatLng,
          initialAddress: stats.location,
        ),
      ),
    );

    if (!mounted || result == null) return;
    final lat = (result['latitude'] as num?)?.toDouble();
    final lng = (result['longitude'] as num?)?.toDouble();
    final address = (result['address'] as String? ?? '').trim();
    if (address.isEmpty && (lat == null || lng == null)) return;

    final approxLocation = getApproximateLocation(address);
    final label = approxLocation.isNotEmpty ? approxLocation : address;
    try {
      await ref.read(workerFeedProvider.notifier).updateLocation(
            location: label,
            latitude: lat,
            longitude: lng,
          );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update location: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    }
  }

  Future<void> _toggleAvailability(bool nextValue) async {
    if (_togglingAvailability) return;
    setState(() => _togglingAvailability = true);
    try {
      await ref.read(workerFeedProvider.notifier).updateAvailability(nextValue);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update availability: $e'),
            backgroundColor: context.sevaColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _togglingAvailability = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final feedState = ref.watch(workerFeedProvider);
    final stats = feedState.stats;
    final jobs = feedState.jobs;
    final isLoading = feedState.isLoading;
    final error = feedState.error;
    final newCount = jobs.where((j) => j.isNew).length;
    final showKycBanner =
        stats.workerId != null && stats.status.toUpperCase() != 'VERIFIED';

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () => ref.read(workerFeedProvider.notifier).refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: SevaCanopyHeader(
              greeting: _timeOfDayGreeting(widget.workerName),
              locationLabel: stats.location.trim().isNotEmpty
                  ? stats.location.trim()
                  : 'Set your location',
              onLocationTap: () => _pickLocation(stats),
              notificationCount: widget.notificationCount,
              onNotificationTap: widget.onNotificationTap,
              headerExtra: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _VerifiedTradeBadge(stats: stats),
                  _AvailabilityPillSwitch(
                    available: stats.isAvailable,
                    loading: _togglingAvailability,
                    onTap: () => _toggleAvailability(!stats.isAvailable),
                  ),
                ],
              ),
            ),
          ),
          if (showKycBanner)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _KycVerificationBanner(
                  status: stats.status,
                  rejectionReason: stats.rejectionReason,
                  onProfileTap: widget.onGoToProfile,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: _QuickAccessSection(
                onMyJobsTap: widget.onGoToJobs,
                onProfileTap: widget.onGoToProfile,
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: _EarningsCard(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Open job requests',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isLoading && newCount > 0) ...[
                    const SizedBox(width: 8),
                    SevaStatusBadge(
                      label: '$newCount open',
                      tone: SevaStatusTone.accent,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isLoading)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: SevaSkeleton(height: 120, radius: AppTheme.radiusCard),
                  ),
                  childCount: 3,
                ),
              ),
            )
          else if (error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _ErrorView(
                onRetry: () => ref.read(workerFeedProvider.notifier).refresh(),
              ),
            )
          else if (jobs.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: SevaEmptyState(
                icon: LucideIcons.briefcase,
                title: 'No open jobs right now',
                message: 'Pull down to refresh for new requests',
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _JobCard(job: jobs[index]),
                ),
                childCount: jobs.length,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _VerifiedTradeBadge extends StatelessWidget {
  const _VerifiedTradeBadge({required this.stats});

  final WorkerStats stats;

  static const Color _canopySurface = Color(0xFF2B2623);
  static const Color _canopyBorder = Color(0xFF3A332F);
  static const Color _canopyTextPrimary = Color(0xFFFAF8F5);
  static const Color _canopyTextMuted = Color(0xFFCFC7BA);

  @override
  Widget build(BuildContext context) {
    final hasTrade =
        stats.categoryName != null && stats.categoryName!.trim().isNotEmpty;
    final trade = hasTrade
        ? SevaTradeCatalog.match(stats.categoryName!)
        : null;
    final isVerified = stats.status.toUpperCase() == 'VERIFIED';
    final isRejected = stats.status.toUpperCase() == 'REJECTED';

    final statusIcon = isVerified
        ? LucideIcons.badgeCheck
        : (isRejected ? LucideIcons.shieldAlert : LucideIcons.clock);
    final statusColor = isVerified
        ? AppTheme.positiveDark
        : (isRejected ? AppTheme.dangerDark : AppTheme.warningDark);
    final label = trade != null
        ? (isVerified ? '${trade.label} · Verified' : trade.label)
        : (isVerified ? 'Verified specialist' : 'Specialist');

    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _canopySurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _canopyBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trade != null) ...[
            SvgPicture.asset(trade.svgAsset, width: 15, height: 15),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hasTrade ? _canopyTextPrimary : _canopyTextMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Icon(statusIcon, size: 13.5, color: statusColor),
        ],
      ),
    );
  }
}

class _AvailabilityPillSwitch extends StatelessWidget {
  const _AvailabilityPillSwitch({
    required this.available,
    required this.loading,
    required this.onTap,
  });

  final bool available;
  final bool loading;
  final VoidCallback onTap;

  static const Color _canopySurface = Color(0xFF2B2623);
  static const Color _canopyBorder = Color(0xFF3A332F);
  static const Color _canopyTextMuted = Color(0xFFCFC7BA);

  @override
  Widget build(BuildContext context) {
    final bg = available ? AppTheme.positiveBgDark : _canopySurface;
    final border = available
        ? AppTheme.positiveDark.withValues(alpha: 0.45)
        : _canopyBorder;
    final fg = available ? AppTheme.positiveDark : _canopyTextMuted;

    return SevaTapScale(
      onTap: loading ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
              )
            else
              Icon(
                available ? LucideIcons.checkCircle2 : LucideIcons.pauseCircle,
                size: 13.5,
                color: fg,
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                available ? 'Available' : 'Unavailable',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KycVerificationBanner extends StatelessWidget {
  const _KycVerificationBanner({
    required this.status,
    this.rejectionReason,
    this.onProfileTap,
  });

  final String status;
  final String? rejectionReason;
  final VoidCallback? onProfileTap;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final isRejected = status.toUpperCase() == 'REJECTED';
    final fg = isRejected ? c.danger : c.warning;
    final bg = isRejected ? c.dangerBg : c.warningBg;
    final title = isRejected
        ? 'Verification needs attention'
        : 'Account verification in review';
    final body = isRejected
        ? ((rejectionReason != null && rejectionReason!.trim().isNotEmpty)
            ? 'Reason: ${rejectionReason!.trim()}'
            : 'Your verification was rejected. Update your profile details to resubmit.')
        : 'Physical KYC verification is pending. You can browse requests now and send quotes once verified.';

    return SevaCard(
      color: bg,
      borderColor: fg.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
            child: Icon(
              isRejected ? LucideIcons.shieldAlert : LucideIcons.shieldCheck,
              size: 18,
              color: fg,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                if (onProfileTap != null) ...[
                  const SizedBox(height: 8),
                  SevaTapScale(
                    onTap: onProfileTap,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isRejected ? 'Update profile' : 'View profile',
                          style: TextStyle(
                            color: fg,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(LucideIcons.arrowRight, size: 13, color: fg),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SevaEmptyState(
      icon: LucideIcons.wifiOff,
      title: 'Could not load jobs',
      message: 'Check your connection and try again',
      actionLabel: 'Retry',
      onAction: onRetry,
    );
  }
}

class _QuickAccessSection extends ConsumerWidget {
  final VoidCallback? onMyJobsTap;
  final VoidCallback? onProfileTap;
  const _QuickAccessSection({this.onMyJobsTap, this.onProfileTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(workerJobsListProvider).jobs;
    final activeCount = jobs.where((j) => j.status == JobStatus.active).length;

    return Row(
      children: [
        Expanded(
          child: _QuickCard(
            label: 'My jobs',
            sublabel: '$activeCount active ${activeCount == 1 ? 'job' : 'jobs'}',
            icon: LucideIcons.briefcase,
            onTap: onMyJobsTap ?? () {},
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickCard(
            label: 'Profile',
            sublabel: 'Edit details',
            icon: LucideIcons.userCog,
            onTap: onProfileTap ?? () {},
          ),
        ),
      ],
    );
  }
}

class _QuickCard extends StatelessWidget {
  final String label;
  final String sublabel;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickCard({
    required this.label,
    required this.sublabel,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return SevaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
            child: Icon(icon, color: c.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sublabel,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsCard extends ConsumerWidget {
  const _EarningsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final stats = ref.watch(workerFeedProvider).stats;

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Today's earnings",
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  SevaCurrency.formatLkr(stats.todayEarnings),
                  style: AppTheme.monoTextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'This month: ${SevaCurrency.formatLkr(stats.monthEarnings)}',
                  style: TextStyle(
                    color: c.textMuted,
                    fontSize: 12,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
            child: Icon(
              LucideIcons.trendingUp,
              color: c.accent,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  final Job job;
  const _JobCard({required this.job});

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  job.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (job.isNew) ...[
                const SizedBox(width: 8),
                const SevaStatusBadge(
                  label: 'New',
                  tone: SevaStatusTone.accent,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            job.description,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(LucideIcons.mapPin, size: 14, color: c.textMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  job.location +
                      (job.distanceKm != null
                          ? ' (${job.distanceKm!.toStringAsFixed(1)} km)'
                          : ''),
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.clock, size: 14, color: c.textMuted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        job.postedAt,
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${SevaCurrency.formatLkr(job.minBudget)} – ${SevaCurrency.formatLkr(job.maxBudget)}',
            style: AppTheme.monoTextStyle(
              color: c.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SevaButton(
                  label: 'View details',
                  variant: SevaButtonVariant.secondary,
                  height: 42,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => JobDetailsScreen(job: job),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SevaButton(
                  label: 'Send quote',
                  height: 42,
                  onPressed: () {
                    context.push('/worker/send-quote', extra: job);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

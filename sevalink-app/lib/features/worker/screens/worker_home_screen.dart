import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/job.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../chat/screens/chat_list_screen.dart';
import '../../dashboard/screens/notifications_drawer.dart';
import '../../jobs/screens/job_location_picker_screen.dart';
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
    this.onGoToProfile,
  });

  final String workerName;
  final int notificationCount;
  final VoidCallback onNotificationTap;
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

  Future<void> _launchDirections(String? locationQuery) async {
    final query = (locationQuery ?? '').trim();
    if (query.isEmpty) return;
    final navUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(query)}',
    );
    try {
      await launchUrl(navUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open Maps: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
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
    final showKycBanner =
        stats.workerId != null && stats.status.toUpperCase() != 'VERIFIED';
    final hasActiveJob = stats.activeJobId != null;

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
              overlappingBottom: _EarningsCockpitCard(stats: stats),
            ),
          ),
          if (showKycBanner)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _KycVerificationBanner(
                  status: stats.status,
                  rejectionReason: stats.rejectionReason,
                  onProfileTap: widget.onGoToProfile,
                ),
              ),
            ),
          if (hasActiveJob)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _OngoingAssignmentCard(
                  stats: stats,
                  onDirections: () => _launchDirections(stats.activeJobLocation),
                  onUpdateStatus: () {
                    context.push('/worker/jobs/${stats.activeJobId}/timeline');
                  },
                ),
              ),
            ),
          if (!stats.isAvailable)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                child: _UnavailableStateCard(
                  loading: _togglingAvailability,
                  onGoAvailable: () => _toggleAvailability(true),
                ),
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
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
                    if (!isLoading && jobs.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      SevaStatusBadge(
                        label: '${jobs.length} open',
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
                      child: SevaSkeleton(
                        height: 146,
                        radius: AppTheme.radiusCard,
                      ),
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
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: _EmptyFeedCard(
                    onRefresh: () =>
                        ref.read(workerFeedProvider.notifier).refresh(),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _OpenJobRequestCard(
                      job: jobs[index],
                      workerLat: stats.latitude,
                      workerLng: stats.longitude,
                    ),
                  ),
                  childCount: jobs.length,
                ),
              ),
          ],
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

class _EarningsCockpitCard extends StatelessWidget {
  const _EarningsCockpitCard({required this.stats});

  final WorkerStats stats;

  List<double> _normalizedSparkline(List<double> raw) {
    if (raw.isEmpty) return List<double>.filled(7, 0.0);
    if (raw.length >= 7) {
      return raw.sublist(raw.length - 7).map((v) => math.max(0.0, v)).toList();
    }
    return [
      ...List<double>.filled(7 - raw.length, 0.0),
      ...raw.map((v) => math.max(0.0, v)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final bars = _normalizedSparkline(stats.weeklyEarnings);
    final rateNum = double.tryParse(stats.hourlyRate.replaceAll(',', '')) ?? 0;
    final rateLabel = stats.rateType.toUpperCase().contains('TASK')
        ? 'Per task'
        : 'Per hour';

    return SevaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's earnings",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        SevaCurrency.formatLkr(stats.todayEarnings),
                        style: AppTheme.monoTextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'This month: ${SevaCurrency.formatLkr(stats.monthEarnings)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _WeeklySparkline(values: bars),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CockpitMetric(
                  value: '${stats.totalJobs}',
                  label: 'Completed',
                ),
              ),
              Container(width: 1, height: 28, color: c.divider),
              Expanded(
                child: _CockpitMetric(
                  value: stats.rating > 0
                      ? stats.rating.toStringAsFixed(1)
                      : '—',
                  label: 'Rating',
                  leadingIcon: stats.rating > 0 ? LucideIcons.star : null,
                  leadingIconColor: c.warning,
                ),
              ),
              Container(width: 1, height: 28, color: c.divider),
              Expanded(
                child: _CockpitMetric(
                  value: SevaCurrency.formatLkr(rateNum),
                  label: rateLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeeklySparkline extends StatelessWidget {
  const _WeeklySparkline({required this.values});

  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final maxVal = values.fold<double>(0.0, (m, v) => v > m ? v : m);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '7-day earnings',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: c.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 38,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(values.length, (i) {
              final v = values[i];
              final isLatest = i == values.length - 1;
              final ratio = maxVal > 0 ? (v / maxVal).clamp(0.0, 1.0) : 0.0;
              final barHeight = v > 0 ? math.max(6.0, 34.0 * ratio) : 4.0;
              final barColor = v <= 0
                  ? c.insetWell
                  : (isLatest
                      ? c.accent
                      : c.accent.withValues(alpha: 0.36));

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _CockpitMetric extends StatelessWidget {
  const _CockpitMetric({
    required this.value,
    required this.label,
    this.leadingIcon,
    this.leadingIconColor,
  });

  final String value;
  final String label;
  final IconData? leadingIcon;
  final Color? leadingIconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingIcon != null) ...[
                  Icon(
                    leadingIcon,
                    size: 13,
                    color: leadingIconColor ?? c.accent,
                  ),
                  const SizedBox(width: 3),
                ],
                Text(
                  value,
                  maxLines: 1,
                  style: AppTheme.monoTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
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
                        Flexible(
                          child: Text(
                            isRejected ? 'Update profile' : 'View profile',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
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

class _OngoingAssignmentCard extends StatelessWidget {
  const _OngoingAssignmentCard({
    required this.stats,
    required this.onDirections,
    required this.onUpdateStatus,
  });

  final WorkerStats stats;
  final VoidCallback onDirections;
  final VoidCallback onUpdateStatus;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final hasLocation = stats.activeJobLocation != null &&
        stats.activeJobLocation!.trim().isNotEmpty;
    final agreedPrice = stats.activeJobAgreedPrice;

    return SevaCard(
      color: c.cardBg,
      borderColor: c.accent.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SevaStatusBadge(
                    label: 'Ongoing assignment',
                    tone: SevaStatusTone.accent,
                    icon: LucideIcons.wrench,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SevaStatusBadge.fromStatus(
                stats.activeJobStatus ?? 'IN_PROGRESS',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            (stats.activeJobTitle ?? '').trim().isNotEmpty
                ? stats.activeJobTitle!.trim()
                : 'Active job',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              if (hasLocation)
                _MetaToken(
                  icon: LucideIcons.mapPin,
                  label: stats.activeJobLocation!.trim(),
                ),
              if (agreedPrice != null && agreedPrice > 0)
                _MetaToken(
                  icon: LucideIcons.banknote,
                  label: SevaCurrency.formatLkr(agreedPrice),
                  mono: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (hasLocation) ...[
                Expanded(
                  child: SevaButton(
                    label: 'Directions',
                    icon: LucideIcons.navigation,
                    variant: SevaButtonVariant.secondary,
                    height: 40,
                    onPressed: onDirections,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SevaButton(
                  label: 'Update status',
                  icon: LucideIcons.arrowRight,
                  height: 40,
                  onPressed: onUpdateStatus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnavailableStateCard extends StatelessWidget {
  const _UnavailableStateCard({
    required this.loading,
    required this.onGoAvailable,
  });

  final bool loading;
  final VoidCallback onGoAvailable;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return SevaCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SevaIllustration.workerUnavailable(height: 148),
          const SizedBox(height: 16),
          Text(
            'You are currently unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'New client requests are paused while you are unavailable. Switch back whenever you are ready to quote.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SevaButton(
            label: 'Go available',
            icon: LucideIcons.checkCircle2,
            loading: loading,
            onPressed: loading ? null : onGoAvailable,
          ),
        ],
      ),
    );
  }
}

class _EmptyFeedCard extends StatelessWidget {
  const _EmptyFeedCard({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return SevaCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SevaIllustration.emptyRequests(height: 148),
          const SizedBox(height: 16),
          Text(
            'No open job requests',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'There are no matching requests in your area right now. Pull down or tap refresh to check again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SevaButton(
            label: 'Refresh feed',
            icon: LucideIcons.refreshCw,
            variant: SevaButtonVariant.secondary,
            onPressed: onRefresh,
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

class _OpenJobRequestCard extends StatelessWidget {
  const _OpenJobRequestCard({
    required this.job,
    this.workerLat,
    this.workerLng,
  });

  final Job job;
  final double? workerLat;
  final double? workerLng;

  String? _resolveDistance() {
    if (job.distanceKm != null) {
      if (job.distanceKm! < 0.1) return '< 0.1 km';
      return '${job.distanceKm!.toStringAsFixed(1)} km';
    }
    return DistanceHelper.formatDistanceKm(
      workerLat,
      workerLng,
      job.latitude,
      job.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final trade = SevaTradeCatalog.match(job.category);
    final isUrgent = job.urgency.toUpperCase() == 'URGENT';
    final approxArea = getApproximateLocation(job.location);
    final areaLabel = approxArea.isNotEmpty ? approxArea : job.location;
    final distanceLabel = _resolveDistance();
    final photoCount = job.photos.length;

    return SevaCard(
      onTap: () => context.push('/worker/job-details', extra: job),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: c.border),
                ),
                child: SvgPicture.asset(trade.svgAsset),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trade.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (isUrgent) ...[
                const SizedBox(width: 8),
                const SevaStatusBadge(
                  label: 'Urgent',
                  tone: SevaStatusTone.danger,
                  icon: LucideIcons.zap,
                ),
              ] else if (job.isNew) ...[
                const SizedBox(width: 8),
                const SevaStatusBadge(
                  label: 'New',
                  tone: SevaStatusTone.accent,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (areaLabel.trim().isNotEmpty)
                _MetaToken(icon: LucideIcons.mapPin, label: areaLabel),
              if (distanceLabel != null)
                _MetaToken(
                  icon: LucideIcons.navigation,
                  label: distanceLabel,
                  mono: true,
                ),
              if (photoCount > 0)
                _MetaToken(
                  icon: LucideIcons.camera,
                  label: '$photoCount',
                  mono: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Budget',
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${SevaCurrency.formatLkr(job.minBudget)} – ${SevaCurrency.formatLkr(job.maxBudget)}',
                        maxLines: 1,
                        style: AppTheme.monoTextStyle(
                          color: c.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: SevaButton(
                  label: 'View & quote',
                  height: 38,
                  onPressed: () =>
                      context.push('/worker/job-details', extra: job),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaToken extends StatelessWidget {
  const _MetaToken({
    required this.icon,
    required this.label,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: c.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? AppTheme.monoTextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    )
                  : TextStyle(
                      color: c.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

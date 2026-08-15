import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'worker_profile_screen.dart';
import 'worker_onboarding_screen.dart';
import 'job_details_screen.dart';
import 'my_jobs_screen.dart';
import '../../chat/screens/chat_list_screen.dart';
import '../../dashboard/screens/notifications_drawer.dart';
import '../../jobs/screens/job_location_picker_screen.dart';
import '../../../data/models/job.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../shared/widgets/seva_widgets.dart';

class WorkerHomeScreen extends ConsumerStatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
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

    return Scaffold(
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
      ),
    );
  }

  Widget _buildBody() {
    final user = ref.watch(authProvider).user;
    final stats = ref.watch(workerFeedProvider).stats;
    final workerName =
        stats.fullName.isNotEmpty ? stats.fullName : (user?.fullName ?? 'Worker');
    final hasNewNotifications = ref.watch(notificationProvider).unreadCount > 0;

    switch (_selectedIndex) {
      case 0:
        return _HomeContent(
          workerName: workerName,
          hasNewNotifications: hasNewNotifications,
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
          hasNewNotifications: hasNewNotifications,
          onGoToJobs: () => _goToTab(1),
          onGoToProfile: () => _goToTab(3),
        );
    }
  }
}

class _HomeContent extends ConsumerWidget {
  final VoidCallback? onGoToJobs;
  final VoidCallback? onGoToProfile;
  final String workerName;
  final bool hasNewNotifications;

  const _HomeContent({
    this.workerName = 'Worker',
    this.hasNewNotifications = false,
    this.onGoToJobs,
    this.onGoToProfile,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final feedState = ref.watch(workerFeedProvider);
    final jobs = feedState.jobs;
    final isLoading = feedState.isLoading;
    final error = feedState.error;
    final newCount = jobs.where((j) => j.isNew).length;

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () => ref.read(workerFeedProvider.notifier).refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _Header(
              workerName: workerName,
              hasNewNotifications: hasNewNotifications,
              stats: feedState.stats,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: _QuickAccessSection(
                onMyJobsTap: onGoToJobs,
                onProfileTap: onGoToProfile,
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
                      'Available jobs',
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
                      label: '$newCount new',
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

class _Header extends ConsumerWidget {
  final String workerName;
  final bool hasNewNotifications;
  final WorkerStats stats;

  const _Header({
    required this.workerName,
    this.hasNewNotifications = false,
    this.stats = const WorkerStats(),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(16, topPadding + 14, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SevaAvatar(
                imageUrl: stats.profileImageUrl,
                name: workerName,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workerName,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stats.categoryName != null && stats.categoryName!.isNotEmpty
                          ? stats.categoryName!
                          : 'Worker dashboard',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SevaTapScale(
                onTap: () => Scaffold.of(context).openEndDrawer(),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.cardBg2,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border),
                      ),
                      child: Icon(
                        LucideIcons.bell,
                        color: c.textPrimary,
                        size: 18,
                      ),
                    ),
                    if (hasNewNotifications)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: c.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.cardBg, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SevaTapScale(
                  onTap: () async {
                    final currentLatLng =
                        (stats.latitude != null && stats.longitude != null)
                            ? LatLng(stats.latitude!, stats.longitude!)
                            : null;
                    final result = await Navigator.push<Map<String, dynamic>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => JobLocationPickerScreen(
                          initialLocation: currentLatLng,
                        ),
                      ),
                    );

                    if (result != null) {
                      final lat = result['latitude'] as double?;
                      final lng = result['longitude'] as double?;
                      final address = result['address'] as String? ?? '';
                      if (address.isNotEmpty) {
                        final approxLocation = getApproximateLocation(address);
                        await ref.read(workerFeedProvider.notifier).updateLocation(
                              location: approxLocation,
                              latitude: lat,
                              longitude: lng,
                            );
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.cardBg2,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.mapPin, color: c.accent, size: 15),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            stats.location.isNotEmpty
                                ? stats.location
                                : 'Set location',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(LucideIcons.chevronRight,
                            color: c.textMuted, size: 15),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                ),
                child: SevaTapScale(
                  onTap: () async {
                    await ref
                        .read(workerFeedProvider.notifier)
                        .updateAvailability(!stats.isAvailable);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: stats.isAvailable ? c.positiveBg : c.cardBg2,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(
                        color: stats.isAvailable
                            ? c.positive.withValues(alpha: 0.35)
                            : c.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: stats.isAvailable ? c.positive : c.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            stats.isAvailable ? 'Available' : 'Busy',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  stats.isAvailable ? c.positive : c.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatChip(
                  value: '${stats.totalJobs}',
                  label: 'Total jobs',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  value: stats.rating > 0
                      ? stats.rating.toStringAsFixed(1)
                      : '—',
                  label: 'Rating',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  value: stats.isAvailable ? 'Active' : 'Paused',
                  label: 'Status',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String value;
  final String label;
  const _StatChip({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabularFigures,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: c.textMuted, fontSize: 11),
          ),
        ],
      ),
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

  String _formatCurrency(int amount) {
    return amount.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final jobs = ref.watch(workerJobsListProvider).jobs;

    final todayStr = DateTime.now().toString().split(' ').first;
    final todayEarnings = jobs
        .where((j) => j.status == JobStatus.completed && j.date == todayStr)
        .fold<int>(0, (sum, j) {
      final cleanStr = j.budget.replaceAll('Rs. ', '').replaceAll(',', '');
      return sum + (int.tryParse(cleanStr) ?? 0);
    });

    final totalEarnings = jobs
        .where((j) => j.status == JobStatus.completed)
        .fold<int>(0, (sum, j) {
      final cleanStr = j.budget.replaceAll('Rs. ', '').replaceAll(',', '');
      return sum + (int.tryParse(cleanStr) ?? 0);
    });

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
                  'Rs. ${_formatCurrency(todayEarnings)}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total earnings: Rs. ${_formatCurrency(totalEarnings)}',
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
            maxLines: 3,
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
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.35,
                ),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  'Rs. ${job.minBudget} - ${job.maxBudget}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => JobDetailsScreen(job: job),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    side: BorderSide(color: c.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    foregroundColor: c.textPrimary,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: const Text('View details'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    context.push('/worker/send-quote', extra: job);
                  },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    elevation: 0,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: const Text('Send quote'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

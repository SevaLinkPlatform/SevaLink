import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_dashboard_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/client_profile_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../jobs/screens/job_location_picker_screen.dart';
import 'notifications_drawer.dart';
import 'search_screen.dart';

// ============================================================================
// DOMAIN MODELS
// ============================================================================

class WorkerProfile {
  final int id;
  final String name;
  final String profession;
  final int hourlyRate;
  final String rateType;
  final double rating;
  final int reviewCount;
  final bool isVerified;
  final String imageUrl;
  final String location;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  const WorkerProfile({
    this.id = 0,
    required this.name,
    required this.profession,
    required this.hourlyRate,
    this.rateType = 'PER_HOUR',
    required this.rating,
    required this.reviewCount,
    required this.isVerified,
    required this.imageUrl,
    this.location = '',
    this.latitude,
    this.longitude,
    this.distanceKm,
  });
}

// ============================================================================
// MAIN DASHBOARD SCREEN
// ============================================================================

class ClientDashboardScreen extends ConsumerStatefulWidget {
  const ClientDashboardScreen({super.key, this.showBottomNav = true});

  final bool showBottomNav;

  @override
  ConsumerState<ClientDashboardScreen> createState() =>
      _ClientDashboardScreenState();
}

class _ClientDashboardScreenState extends ConsumerState<ClientDashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final int _currentNavIndex = 0;

  void _onNavTapped(int index) {
    if (index == _currentNavIndex) return;
    switch (index) {
      case 0:
        break;
      case 1:
        context.go('/client/jobs');
        break;
      case 2:
        context.go('/client/chat');
        break;
      case 3:
        context.go('/client/profile');
        break;
    }
  }

  void _openSearch([String? initialCategory]) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            SearchScreen(initialCategory: initialCategory),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: SevaMotion.easeOut,
          );
          return FadeTransition(opacity: curved, child: child);
        },
        transitionDuration: SevaMotion.enter,
      ),
    );
  }

  Future<void> _pickLocation(double? latitude, double? longitude) async {
    final currentLatLng = (latitude != null && longitude != null)
        ? LatLng(latitude, longitude)
        : null;
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => JobLocationPickerScreen(initialLocation: currentLatLng),
      ),
    );

    if (!mounted || result == null) return;

    final lat = result['latitude'] as double?;
    final lng = result['longitude'] as double?;
    final address = result['address'] as String? ?? '';
    if (address.isNotEmpty) {
      final approxLocation = getApproximateLocation(address);
      ref.read(authProvider.notifier).updateLocation(
            location: approxLocation,
            latitude: lat,
            longitude: lng,
          );

      final currentProfile = ref.read(clientProfileProvider).asData?.value;
      final currentAuthUser = ref.read(authProvider).user;
      final fullName = (currentProfile?.fullName.isNotEmpty == true)
          ? currentProfile!.fullName
          : (currentAuthUser?.fullName ?? '');
      final phone = (currentProfile?.phoneNumber.isNotEmpty == true)
          ? currentProfile!.phoneNumber
          : (currentAuthUser?.phoneNumber ?? '');
      if (fullName.isNotEmpty) {
        ref.read(clientProfileProvider.notifier).updateProfile(
              fullName: fullName,
              phoneNumber: phone,
              location: approxLocation,
            );
      }
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    int clientId = 0;
    String displayFullName = '';
    String displayLocation = 'Set your location';
    double? latitude;
    double? longitude;

    try {
      final authState = ref.watch(authProvider);
      final user = authState.user;
      if (user != null) {
        clientId = user.id;
        if (user.fullName.isNotEmpty) {
          displayFullName = user.fullName;
        }
      }
      final location = authState.profileExtra.location;
      if (location.isNotEmpty) {
        displayLocation = location;
      }
      latitude = authState.profileExtra.latitude;
      longitude = authState.profileExtra.longitude;
    } catch (_) {
      // Keep layout stable if provider is not yet ready
    }

    final notificationState = ref.watch(notificationProvider);
    final statsAsync = clientId > 0
        ? ref.watch(clientJobStatsProvider(clientId))
        : const AsyncValue<Map<String, dynamic>>.data({});
    final allJobsAsync = clientId > 0
        ? ref.watch(
            clientJobsProvider(
              ClientJobsParams(clientId: clientId, status: 'ALL'),
            ),
          )
        : const AsyncValue<List<Map<String, dynamic>>>.data([]);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: c.bodyBg,
      endDrawer: const NotificationsDrawer(),
      body: RefreshIndicator(
        color: c.accent,
        onRefresh: () async {
          ref.invalidate(topWorkersProvider);
          if (clientId > 0) {
            ref.invalidate(clientJobStatsProvider(clientId));
            ref.invalidate(clientJobsProvider);
          }
          await ref.read(notificationProvider.notifier).fetchNotifications();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SevaCanopyHeader(
                greeting: _timeOfDayGreeting(displayFullName),
                locationLabel: displayLocation,
                onLocationTap: () => _pickLocation(latitude, longitude),
                notificationCount: notificationState.unreadCount,
                onNotificationTap: () =>
                    _scaffoldKey.currentState?.openEndDrawer(),
                overlappingBottom: _buildOverlappingSearchBar(c),
              ),
              const SizedBox(height: 18),
              _buildPrimaryActionDeck(
                c,
                statsAsync.asData?.value ?? const {},
                allJobsAsync.asData?.value ?? const [],
              ),
              _buildLiveStatusBanner(
                c,
                allJobsAsync.asData?.value ?? const [],
              ),
              const SizedBox(height: 24),
              _buildServiceCategories(c),
              const SizedBox(height: 26),
              _buildVerifiedSpecialists(c, latitude, longitude),
              const SizedBox(height: 26),
              _buildTrustBanner(c),
              const SizedBox(height: 32),
            ],
          ),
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

  Widget _buildOverlappingSearchBar(SevaLinkColors c) {
    return SevaTapScale(
      onTap: () => _openSearch(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.border, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? 0.28 : 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(LucideIcons.search, color: c.accent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Search trades or specialists...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryActionDeck(
    SevaLinkColors c,
    Map<String, dynamic> stats,
    List<Map<String, dynamic>> jobs,
  ) {
    final openFromStats = (stats['open'] as num?)?.toInt() ?? 0;
    final activeFromStats = (stats['active'] as num?)?.toInt() ?? 0;

    final openJobs = jobs
        .where((j) => (j['status'] ?? '').toString().toUpperCase() == 'OPEN')
        .toList();
    final activeJobs = jobs.where((j) {
      final s = (j['status'] ?? '').toString().toUpperCase();
      return s == 'ASSIGNED' || s == 'IN_PROGRESS';
    }).toList();

    final openCount = math.max(openFromStats, openJobs.length);
    final activeCount = math.max(activeFromStats, activeJobs.length);
    final totalPending = openCount + activeCount;
    final totalQuotes = openJobs.fold<int>(
      0,
      (sum, j) => sum + ((j['quoteCount'] as num?)?.toInt() ?? 0),
    );

    final String activeSubtitle;
    if (activeCount > 0 && openCount > 0) {
      activeSubtitle = '$activeCount active · $openCount open';
    } else if (activeCount > 0) {
      activeSubtitle = '$activeCount in progress';
    } else if (totalQuotes > 0) {
      activeSubtitle = '$totalQuotes ${totalQuotes == 1 ? 'quote' : 'quotes'} ready';
    } else if (openCount > 0) {
      activeSubtitle = '$openCount open ${openCount == 1 ? 'request' : 'requests'}';
    } else {
      activeSubtitle = 'Track ongoing work';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SevaCard(
                onTap: () => context.push('/client/jobs/post'),
                color: c.accent,
                borderColor: c.accent,
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusControl),
                          ),
                          child: const Icon(
                            LucideIcons.filePlus,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        Icon(
                          LucideIcons.arrowUpRight,
                          color: Colors.white.withValues(alpha: 0.85),
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Post a job',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Get quotes from specialists',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SevaCard(
                onTap: () => context.go('/client/jobs'),
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusControl),
                          ),
                          child: Icon(
                            LucideIcons.briefcase,
                            color: c.accent,
                            size: 18,
                          ),
                        ),
                        if (totalPending > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$totalPending',
                              style: TextStyle(
                                color: c.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          )
                        else
                          Icon(
                            LucideIcons.chevronRight,
                            color: c.textMuted,
                            size: 16,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active jobs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          activeSubtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _firstNameOf(String? raw, {String fallback = 'Specialist'}) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return fallback;
    return trimmed.split(RegExp(r'\s+')).first;
  }

  Widget _buildLiveStatusBanner(
    SevaLinkColors c,
    List<Map<String, dynamic>> jobs,
  ) {
    if (jobs.isEmpty) return const SizedBox.shrink();

    Map<String, dynamic>? enRouteJob;
    Map<String, dynamic>? inProgressJob;
    Map<String, dynamic>? quotesReadyJob;

    for (final job in jobs) {
      final status = (job['status'] ?? '').toString().toUpperCase();
      final timeline =
          (job['latestTimelineStatus'] ?? '').toString().toUpperCase();
      final isTerminal = status == 'COMPLETED' || status == 'CANCELLED';

      if (!isTerminal && timeline == 'WORKER_EN_ROUTE' && enRouteJob == null) {
        enRouteJob = job;
      } else if (!isTerminal &&
          (status == 'IN_PROGRESS' ||
              timeline == 'ARRIVED' ||
              timeline == 'JOB_STARTED' ||
              timeline == 'JOB_ONGOING' ||
              timeline == 'IN_PROGRESS' ||
              timeline == 'JOB_COMPLETED_WORKER' ||
              (status == 'ASSIGNED' && job['jobStartedAt'] != null)) &&
          inProgressJob == null) {
        inProgressJob = job;
      } else if (status == 'OPEN' &&
          ((job['quoteCount'] as num?)?.toInt() ?? 0) > 0 &&
          quotesReadyJob == null) {
        quotesReadyJob = job;
      }
    }

    if (enRouteJob != null) {
      final jobId = enRouteJob['id'];
      final firstName = _firstNameOf(enRouteJob['assignedWorkerName']?.toString());
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: _buildBannerCard(
          c: c,
          leading: SevaAvatar(
            imageUrl: enRouteJob['assignedWorkerAvatar']?.toString(),
            name: enRouteJob['assignedWorkerName']?.toString() ?? firstName,
            radius: 20,
            verified: true,
          ),
          title: '$firstName arriving',
          subtitle: '#SV-$jobId · On the way',
          actionLabel: 'Track',
          onTap: () => context.push('/client/jobs/$jobId/timeline'),
        ),
      );
    }

    if (inProgressJob != null) {
      final jobId = inProgressJob['id'];
      final firstName =
          _firstNameOf(inProgressJob['assignedWorkerName']?.toString());
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: _buildBannerCard(
          c: c,
          leading: SevaAvatar(
            imageUrl: inProgressJob['assignedWorkerAvatar']?.toString(),
            name: inProgressJob['assignedWorkerName']?.toString() ?? firstName,
            radius: 20,
            verified: true,
          ),
          title: 'Job in progress',
          subtitle: '#SV-$jobId · $firstName on site',
          actionLabel: 'View',
          onTap: () => context.push('/client/jobs/$jobId/timeline'),
        ),
      );
    }

    if (quotesReadyJob != null) {
      final jobId = quotesReadyJob['id'];
      final quoteCount = (quotesReadyJob['quoteCount'] as num?)?.toInt() ?? 0;
      final lowestPrice = quotesReadyJob['lowestQuotePrice'] as num?;
      final avatars = (quotesReadyJob['quoteWorkerAvatars'] as List?)
              ?.map((e) => e?.toString() ?? '')
              .toList() ??
          const <String>[];
      final names = (quotesReadyJob['quoteWorkerNames'] as List?)
              ?.map((e) => e?.toString() ?? 'Specialist')
              .toList() ??
          const <String>[];

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: _buildBannerCard(
          c: c,
          leading: _OverlappingAvatarStack(
            avatars: avatars,
            names: names,
            count: math.min(3, math.max(1, quoteCount)),
          ),
          title: '$quoteCount ${quoteCount == 1 ? 'quote' : 'quotes'} ready',
          subtitle: lowestPrice != null
              ? 'From ${SevaCurrency.formatLkr(lowestPrice)}'
              : 'Compare offers',
          actionLabel: 'Compare',
          onTap: () => context.push(
            '/client/jobs/$jobId/quotes',
            extra: quotesReadyJob,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildBannerCard({
    required SevaLinkColors c,
    required Widget leading,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return SevaCard(
      onTap: onTap,
      color: c.surface2,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              actionLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCategories(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Browse trades',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent: 94,
              crossAxisSpacing: 8,
              mainAxisSpacing: 10,
            ),
            itemCount: SevaTradeCatalog.all.length,
            itemBuilder: (context, index) {
              final item = SevaTradeCatalog.all[index];
              return SevaTradeTile(
                item: item,
                iconSize: 32,
                onTap: () => _openSearch(item.key.toUpperCase()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVerifiedSpecialists(
    SevaLinkColors c,
    double? clientLat,
    double? clientLng,
  ) {
    final topWorkersAsync = ref.watch(topWorkersProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Verified specialists',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _openSearch(),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'View all',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: c.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          topWorkersAsync.when(
            loading: () => Column(
              children: List.generate(
                3,
                (i) => Padding(
                  padding: EdgeInsets.only(bottom: i == 2 ? 0 : 12),
                  child: SevaCard(
                    child: Row(
                      children: [
                        const SevaSkeleton(
                          width: 56,
                          height: 56,
                          radius: AppTheme.radiusCard,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              SevaSkeleton(width: 140, height: 15),
                              SizedBox(height: 8),
                              SevaSkeleton(width: 90, height: 12),
                              SizedBox(height: 8),
                              SevaSkeleton(width: 110, height: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            error: (err, stack) => SevaCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SevaEmptyState(
                icon: LucideIcons.alertTriangle,
                title: 'Unable to load specialists',
                message: 'Check your connection and try again.',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(topWorkersProvider),
              ),
            ),
            data: (workersList) {
              if (workersList.isEmpty) {
                return SevaCard(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SevaEmptyState(
                    icon: LucideIcons.users,
                    title: 'No specialists available yet',
                    message: 'Search by trade or post a job to receive quotes.',
                    actionLabel: 'Search specialists',
                    onAction: () => _openSearch(),
                  ),
                );
              }
              return _buildWorkerList(c, workersList, clientLat, clientLng);
            },
          ),
        ],
      ),
    );
  }

  String? _formatWorkerDistance(
    WorkerProfile worker,
    double? clientLat,
    double? clientLng,
  ) {
    final computed = DistanceHelper.formatDistanceKm(
      clientLat,
      clientLng,
      worker.latitude,
      worker.longitude,
    );
    if (computed != null) return computed;

    final km = worker.distanceKm;
    if (km == null || !km.isFinite || km <= 0) return null;
    if (km < 0.1) return '< 0.1 km';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  Widget _buildWorkerList(
    SevaLinkColors c,
    List<WorkerProfile> workers,
    double? clientLat,
    double? clientLng,
  ) {
    return ListView.separated(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: workers.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final worker = workers[index];
        final distanceLabel =
            _formatWorkerDistance(worker, clientLat, clientLng);
        final rateText = worker.hourlyRate > 0
            ? SevaCurrency.formatLkr(worker.hourlyRate)
            : 'Quote';
        final rateUnit = worker.hourlyRate > 0
            ? SevaCurrency.formatRateUnit(worker.rateType)
            : 'on request';

        return SevaCard(
          onTap: () {
            if (worker.id != 0) {
              context.push('/client/worker/${worker.id}');
            }
          },
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SevaAvatar(
                imageUrl: worker.imageUrl,
                name: worker.name,
                radius: 26,
                verified: worker.isVerified,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                worker.name,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: c.surface2,
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusTag),
                                  border: Border.all(color: c.border),
                                ),
                                child: Text(
                                  worker.profession,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              rateText,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: c.accent,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                            Text(
                              rateUnit,
                              style: TextStyle(
                                fontSize: 11,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (worker.location.isNotEmpty || distanceLabel != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.mapPin,
                            size: 13,
                            color: c.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              worker.location.isNotEmpty
                                  ? worker.location
                                  : 'Nearby',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                          if (distanceLabel != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.insetWell,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                distanceLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(height: 9),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.star,
                              color: c.warning,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              worker.rating.toStringAsFixed(1),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: c.textPrimary,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                        if (worker.isVerified)
                          const Flexible(
                            child: SevaStatusBadge(
                              label: 'Verified',
                              tone: SevaStatusTone.positive,
                              icon: LucideIcons.shieldCheck,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTrustBanner(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SevaCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                  ),
                  child: Icon(
                    LucideIcons.shieldCheck,
                    color: c.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Why SevaLink',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTrustRow(c, 'All specialists are background verified'),
            const SizedBox(height: 10),
            _buildTrustRow(c, 'Dual-confirmed payment protection'),
            const SizedBox(height: 10),
            _buildTrustRow(c, 'Direct chat and live job tracking'),
          ],
        ),
      ),
    );
  }

  Widget _buildTrustRow(SevaLinkColors c, String text) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: c.positiveBg,
            shape: BoxShape.circle,
          ),
          child: Icon(LucideIcons.check, color: c.positive, size: 12),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverlappingAvatarStack extends StatelessWidget {
  const _OverlappingAvatarStack({
    required this.avatars,
    required this.names,
    required this.count,
  });

  final List<String> avatars;
  final List<String> names;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final items = count.clamp(1, 3);
    const radius = 15.0;
    const step = 17.0;
    final totalWidth = (radius * 2 + 4) + (items - 1) * step;

    return SizedBox(
      width: totalWidth,
      height: radius * 2 + 4,
      child: Stack(
        children: List.generate(items, (i) {
          final url = i < avatars.length && avatars[i].isNotEmpty
              ? avatars[i]
              : null;
          final name = i < names.length && names[i].isNotEmpty
              ? names[i]
              : 'S';
          return Positioned(
            left: i * step,
            child: Container(
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                color: c.surface2,
                shape: BoxShape.circle,
              ),
              child: SevaAvatar(
                imageUrl: url,
                name: name,
                radius: radius,
              ),
            ),
          );
        }),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_dashboard_provider.dart';
import '../../../providers/client_profile_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../jobs/screens/job_location_picker_screen.dart';
import 'notifications_drawer.dart';
import 'search_screen.dart';

// ============================================================================
// DOMAIN MODELS
// ============================================================================

class ServiceCategory {
  final String title;
  final IconData icon;
  final Color bgColor;
  final Color iconColor;

  const ServiceCategory({
    required this.title,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
  });
}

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

  final List<ServiceCategory> _categories = const [
    ServiceCategory(
      title: 'Electrician',
      icon: LucideIcons.zap,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Plumber',
      icon: LucideIcons.wrench,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Carpenter',
      icon: LucideIcons.hammer,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Painter',
      icon: LucideIcons.paintbrush,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Cleaner',
      icon: LucideIcons.sparkles,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Mechanic',
      icon: LucideIcons.settings,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Gardener',
      icon: LucideIcons.leaf,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
    ServiceCategory(
      title: 'Technician',
      icon: LucideIcons.laptop,
      bgColor: AppTheme.accentSoftLight,
      iconColor: AppTheme.primaryColor,
    ),
  ];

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

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    String displayFullName = 'SevaLink User';
    String displayLocation = 'Set your location';
    double? latitude;
    double? longitude;

    try {
      final authState = ref.watch(authProvider);
      final user = authState.user;
      if (user != null && user.fullName.isNotEmpty) {
        displayFullName = user.fullName;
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
    final hasNewNotifications = notificationState.unreadCount > 0;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: c.bodyBg,
      endDrawer: const NotificationsDrawer(),
      body: RefreshIndicator(
        color: c.accent,
        onRefresh: () async {
          ref.invalidate(topWorkersProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(
                c,
                displayFullName,
                displayLocation,
                hasNewNotifications,
                latitude,
                longitude,
              ),
              const SizedBox(height: 20),
              _buildQuickActionCards(c),
              const SizedBox(height: 28),
              _buildServiceCategories(c),
              const SizedBox(height: 28),
              _buildTopRatedWorkers(c),
              const SizedBox(height: 28),
              _buildTrustBanner(c),
              const SizedBox(height: 36),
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

  Widget _buildHeader(
    SevaLinkColors c,
    String userName,
    String userLocation,
    bool hasNewNotifications,
    double? latitude,
    double? longitude,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () => _pickLocation(latitude, longitude),
                        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.mapPin,
                                color: c.accent,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  userLocation,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                LucideIcons.chevronRight,
                                color: c.textMuted,
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SevaTapScale(
                  onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: c.cardBg2,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.border, width: 1),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          LucideIcons.bell,
                          color: c.textPrimary,
                          size: 20,
                        ),
                        if (hasNewNotifications)
                          Positioned(
                            top: 8,
                            right: 9,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.accent,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.cardBg2, width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SevaTapScale(
              onTap: () => _openSearch(),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: c.cardBg2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: c.border, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.search, color: c.textMuted, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search for services or workers...',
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCards(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Row(
        children: [
          Expanded(
            child: SevaCard(
              onTap: () => context.push('/client/jobs/post'),
              color: c.accent,
              borderColor: c.accent,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    child: const Icon(
                      LucideIcons.filePlus,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Post a job',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Get quotes from workers',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SevaCard(
              onTap: () => context.go('/client/jobs'),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    child: Icon(
                      LucideIcons.briefcase,
                      color: c.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'My jobs',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Track ongoing work',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCategories(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Service categories',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent: 96,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
            ),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final cat = _categories[index];
              return SevaTapScale(
                onTap: () => _openSearch(cat.title.toUpperCase()),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Container(
                      height: 58,
                      width: 58,
                      decoration: BoxDecoration(
                        color: c.cardBg,
                        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                        border: Border.all(color: c.border, width: 1),
                      ),
                      child: Icon(
                        cat.icon,
                        color: c.accent,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cat.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopRatedWorkers(SevaLinkColors c) {
    final topWorkersAsync = ref.watch(topWorkersProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Top rated workers',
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
                title: 'Unable to load workers',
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
                    title: 'No workers available yet',
                    message: 'Search by category or post a job to receive quotes.',
                    actionLabel: 'Search workers',
                    onAction: () => _openSearch(),
                  ),
                );
              }
              return _buildWorkerList(c, workersList);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWorkerList(SevaLinkColors c, List<WorkerProfile> workers) {
    return ListView.separated(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: workers.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final worker = workers[index];
        return SevaCard(
          onTap: () {
            if (worker.id != 0) {
              context.push('/client/worker/${worker.id}');
            }
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SevaAvatar(
                imageUrl: worker.imageUrl,
                name: worker.name,
                radius: 28,
                verified: worker.isVerified,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            worker.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Rs. ${worker.hourlyRate}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            worker.profession,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textSecondary,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'per hour',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.star,
                                color: c.warning,
                                size: 15,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  worker.rating.toStringAsFixed(1),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: c.textPrimary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '(${worker.reviewCount})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 13,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (worker.isVerified) ...[
                          const SizedBox(width: 8),
                          const Flexible(
                            child: SevaStatusBadge(
                              label: 'Verified',
                              tone: SevaStatusTone.positive,
                              icon: LucideIcons.shieldCheck,
                            ),
                          ),
                        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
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
                Text(
                  'Why SevaLink',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTrustRow(c, 'All workers are background verified'),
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

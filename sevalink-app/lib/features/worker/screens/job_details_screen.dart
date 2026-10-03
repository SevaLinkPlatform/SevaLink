import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geocoding/geocoding.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/job.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class JobDetailsScreen extends ConsumerWidget {
  final Job job;

  const JobDetailsScreen({super.key, required this.job});

  Future<void> _openMap(BuildContext context) async {
    final hasCoords = job.latitude != null && job.longitude != null;
    final query = hasCoords
        ? '${job.latitude},${job.longitude}'
        : Uri.encodeComponent(job.location);
    final Uri mapUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$query',
    );
    try {
      await launchUrl(mapUrl, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open map: $e')),
        );
      }
    }
  }

  void _openPhotoViewer(BuildContext context, int initialIndex) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (ctx) => _PhotoGalleryDialog(
        photos: job.photos,
        initialIndex: initialIndex,
      ),
    );
  }

  String? _resolveDistance(WorkerStats stats) {
    if (job.distanceKm != null) {
      if (job.distanceKm! < 0.1) return '< 0.1 km';
      return '${job.distanceKm!.toStringAsFixed(1)} km';
    }
    return DistanceHelper.formatDistanceKm(
      stats.latitude,
      stats.longitude,
      job.latitude,
      job.longitude,
    );
  }

  String _formatUrgencyLabel(String urgency) {
    final upper = urgency.trim().toUpperCase();
    return switch (upper) {
      'URGENT' => 'Urgent',
      'THIS_WEEK' => 'This week',
      'TODAY' => 'Today',
      _ => 'Flexible',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final stats = ref.watch(workerFeedProvider).stats;
    final distanceLabel = _resolveDistance(stats);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Job details',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitleCard(c, distanceLabel),
            const SizedBox(height: 14),
            _buildBudgetCard(c),
            if (job.photos.isNotEmpty) ...[
              const SizedBox(height: 14),
              _buildPhotoGallerySection(context, c),
            ],
            const SizedBox(height: 14),
            _buildSection(
              c: c,
              title: 'Scope of work',
              icon: LucideIcons.fileText,
              child: Text(
                job.description,
                style: TextStyle(
                  fontSize: 14,
                  color: c.textSecondary,
                  height: 1.6,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SevaCard(
              onTap: () => _openMap(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 17, color: c.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Service location',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.divider),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusControl),
                        ),
                        child: Icon(LucideIcons.map, color: c.accent, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job.location,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            if (distanceLabel != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                '$distanceLabel away from your base',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ],
                            const SizedBox(height: 2),
                            Text(
                              'Tap to open in Maps',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.accent,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        LucideIcons.externalLink,
                        size: 16,
                        color: c.textMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AbsorbPointer(
                    child: _EmbeddedMap(
                      location: job.location,
                      latitude: job.latitude,
                      longitude: job.longitude,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSection(
              c: c,
              title: 'Job summary',
              icon: LucideIcons.info,
              child: Column(
                children: [
                  _buildDetailRow(
                    c,
                    LucideIcons.tag,
                    'Trade category',
                    SevaTradeCatalog.match(job.category).label,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    c,
                    LucideIcons.zap,
                    'Urgency',
                    _formatUrgencyLabel(job.urgency),
                  ),
                  if (job.postedAt.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      c,
                      LucideIcons.clock,
                      'Posted',
                      job.postedAt,
                    ),
                  ],
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    c,
                    LucideIcons.activity,
                    'Status',
                    job.isNew ? 'Open for quotes' : 'Active',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildClientCard(c),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(context, c),
    );
  }

  Widget _buildTitleCard(SevaLinkColors c, String? distanceLabel) {
    final trade = SevaTradeCatalog.match(job.category);
    final isUrgent = job.urgency.toUpperCase() == 'URGENT';
    final approxArea = getApproximateLocation(job.location);
    final areaLabel = approxArea.isNotEmpty ? approxArea : job.location;

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(trade.svgAsset, width: 15, height: 15),
                    const SizedBox(width: 5),
                    Text(
                      trade.label,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (isUrgent)
                const SevaStatusBadge(
                  label: 'Urgent',
                  tone: SevaStatusTone.danger,
                  icon: LucideIcons.zap,
                )
              else if (job.isNew)
                const SevaStatusBadge(
                  label: 'New',
                  tone: SevaStatusTone.accent,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            job.title,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (areaLabel.trim().isNotEmpty)
                _buildMetaToken(c, LucideIcons.mapPin, areaLabel),
              if (distanceLabel != null)
                _buildMetaToken(
                  c,
                  LucideIcons.navigation,
                  distanceLabel,
                  mono: true,
                ),
              if (job.postedAt.trim().isNotEmpty)
                _buildMetaToken(c, LucideIcons.clock, job.postedAt),
              if (job.photos.isNotEmpty)
                _buildMetaToken(
                  c,
                  LucideIcons.camera,
                  '${job.photos.length} ${job.photos.length == 1 ? 'photo' : 'photos'}',
                  mono: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaToken(
    SevaLinkColors c,
    IconData icon,
    String label, {
    bool mono = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c.textMuted),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: mono
                  ? AppTheme.monoTextStyle(
                      fontSize: 12,
                      color: c.textSecondary,
                    )
                  : TextStyle(
                      fontSize: 12,
                      color: c.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetCard(SevaLinkColors c) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
            child: Icon(LucideIcons.wallet, color: c.accent, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Client budget range',
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  '${SevaCurrency.formatLkr(job.minBudget)} – ${SevaCurrency.formatLkr(job.maxBudget)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.monoTextStyle(
                    color: c.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGallerySection(BuildContext context, SevaLinkColors c) {
    return _buildSection(
      c: c,
      title: 'Site photos (${job.photos.length})',
      icon: LucideIcons.camera,
      child: SizedBox(
        height: 118,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: job.photos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final photoUrl = job.photos[index];
            return SevaTapScale(
              onTap: () => _openPhotoViewer(context, index),
              child: Container(
                width: 150,
                height: 118,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: c.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      LucideIcons.imageOff,
                      size: 24,
                      color: c.textMuted,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSection({
    required SevaLinkColors c,
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),
          child,
        ],
      ),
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
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.cardBg2,
            borderRadius: BorderRadius.circular(AppTheme.radiusTag),
          ),
          child: Icon(icon, size: 16, color: c.textSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClientCard(SevaLinkColors c) {
    final displayName =
        job.clientName.trim().isNotEmpty ? job.clientName.trim() : 'Client';
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.user, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Text(
                'Posted by',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              SevaAvatar(name: displayName, radius: 24, verified: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(LucideIcons.badgeCheck,
                            size: 14, color: c.positive),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Verified client',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.positive,
                              fontWeight: FontWeight.w500,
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
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, SevaLinkColors c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: SevaButton(
                label: 'Go back',
                variant: SevaButtonVariant.secondary,
                onPressed: () => context.pop(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: SevaButton(
                label: 'Send quote',
                icon: LucideIcons.send,
                onPressed: () {
                  context.push('/worker/send-quote', extra: job);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoGalleryDialog extends StatefulWidget {
  const _PhotoGalleryDialog({
    required this.photos,
    required this.initialIndex,
  });

  final List<String> photos;
  final int initialIndex;

  @override
  State<_PhotoGalleryDialog> createState() => _PhotoGalleryDialogState();
}

class _PhotoGalleryDialogState extends State<_PhotoGalleryDialog> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'Photo ${_currentIndex + 1} of ${widget.photos.length}',
                style: AppTheme.monoTextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, color: Colors.white),
                tooltip: 'Close',
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 360,
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    child: Image.network(
                      widget.photos[index],
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          LucideIcons.imageOff,
                          color: Colors.white70,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmbeddedMap extends StatefulWidget {
  final String location;
  final double? latitude;
  final double? longitude;
  const _EmbeddedMap({
    required this.location,
    this.latitude,
    this.longitude,
  });

  @override
  State<_EmbeddedMap> createState() => _EmbeddedMapState();
}

class _EmbeddedMapState extends State<_EmbeddedMap> {
  LatLng? _target;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (widget.latitude != null && widget.longitude != null) {
      _target = LatLng(widget.latitude!, widget.longitude!);
      _isLoading = false;
    } else {
      _loadCoordinates();
    }
  }

  Future<void> _loadCoordinates() async {
    try {
      final locations = await locationFromAddress(widget.location);
      if (!mounted) return;
      if (locations.isNotEmpty) {
        setState(() {
          _target = LatLng(locations.first.latitude, locations.first.longitude);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    if (_isLoading) {
      return SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator(color: c.accent)),
      );
    }

    if (_target == null) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.mapPinOff, color: c.textMuted, size: 26),
              const SizedBox(height: 8),
              Flexible(
                child: Text(
                  'Map preview unavailable for ${widget.location}',
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 184,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: _target!, zoom: 14),
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        markers: {
          Marker(
            markerId: const MarkerId('job_location'),
            position: _target!,
          ),
        },
      ),
    );
  }
}

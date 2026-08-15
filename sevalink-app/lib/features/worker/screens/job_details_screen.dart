import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
import '../../../data/models/job.dart';
import '../../../shared/widgets/seva_widgets.dart';

class JobDetailsScreen extends StatelessWidget {
  final Job job;

  const JobDetailsScreen({super.key, required this.job});

  Future<void> _openMap(String location, BuildContext context) async {
    final Uri mapUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(location)}',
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

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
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
            _buildTitleCard(c),
            const SizedBox(height: 14),
            _buildBudgetCard(c),
            const SizedBox(height: 14),
            _buildSection(
              c: c,
              title: 'Job description',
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
              onTap: () => _openMap(job.location, context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 17, color: c.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Location',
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
                            if (job.distanceKm != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${job.distanceKm!.toStringAsFixed(1)} km away from you',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 2),
                            Text(
                              'Tap to view on full map',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.accent,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(LucideIcons.externalLink,
                          size: 16, color: c.textMuted),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AbsorbPointer(
                    child: _EmbeddedMap(location: job.location),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSection(
              c: c,
              title: 'Job details',
              icon: LucideIcons.info,
              child: Column(
                children: [
                  _buildDetailRow(
                      c, LucideIcons.tag, 'Category', job.category),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                      c, LucideIcons.clock, 'Posted', job.postedAt),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    c,
                    LucideIcons.activity,
                    'Status',
                    job.isNew ? 'Newly posted' : 'Active',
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

  Widget _buildTitleCard(SevaLinkColors c) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (job.isNew)
                const SevaStatusBadge(
                  label: 'New',
                  tone: SevaStatusTone.accent,
                ),
              SevaStatusBadge(
                label: job.category,
                tone: SevaStatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),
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
          Row(
            children: [
              Expanded(
                child: _buildMetaPill(
                  c,
                  LucideIcons.mapPin,
                  job.location +
                      (job.distanceKm != null
                          ? ' (${job.distanceKm!.toStringAsFixed(1)} km)'
                          : ''),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _buildMetaPill(c, LucideIcons.clock, job.postedAt),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaPill(SevaLinkColors c, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.cardBg2,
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
              style: TextStyle(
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
                  'Budget range',
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  'Rs. ${job.minBudget} - ${job.maxBudget}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
        ],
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
              Text(
                title,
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
              const SevaAvatar(name: 'Client', radius: 24, verified: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Client',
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
                        Text(
                          'Verified client',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.positive,
                            fontWeight: FontWeight.w500,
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

class _EmbeddedMap extends StatefulWidget {
  final String location;
  const _EmbeddedMap({required this.location});

  @override
  State<_EmbeddedMap> createState() => _EmbeddedMapState();
}

class _EmbeddedMapState extends State<_EmbeddedMap> {
  LatLng? _target;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCoordinates();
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
        height: 140,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.mapPinOff, color: c.textMuted, size: 28),
              const SizedBox(height: 8),
              Flexible(
                child: Text(
                  'Could not load map for ${widget.location}',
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
      height: 190,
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

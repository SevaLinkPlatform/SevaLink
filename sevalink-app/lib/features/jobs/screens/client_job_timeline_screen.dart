import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import 'rate_worker_screen.dart';

class ClientJobTimelineScreen extends ConsumerStatefulWidget {
  final int jobId;
  const ClientJobTimelineScreen({super.key, required this.jobId});

  @override
  ConsumerState<ClientJobTimelineScreen> createState() =>
      _ClientJobTimelineScreenState();
}

class _ClientJobTimelineScreenState
    extends ConsumerState<ClientJobTimelineScreen> {
  bool _isLoading = true;
  bool _isConfirmingArrival = false;
  bool _isConfirmingPayment = false;
  String? _error;
  Map<String, dynamic>? _jobDetails;
  List<dynamic> _timeline = [];
  Map<String, dynamic>? _assignedWorker;
  bool _hasReviewed = false;

  Timer? _pollingTimer;
  Timer? _workTicker;
  DateTime _now = DateTime.now();
  GoogleMapController? _mapController;

  List<LatLng> _routePoints = [];
  bool _isFetchingRoute = false;
  bool _mapExpanded = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _startPolling();
  }

  @override
  void dispose() {
    _stopPolling();
    _stopWorkTicker();
    _mapController?.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _fetchData(background: true);
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void _syncWorkTicker() {
    final active = _isStepCompleted('JOB_STARTED') && !_isStepCompleted('JOB_DONE');
    if (active && _workTicker == null) {
      _workTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _now = DateTime.now());
        }
      });
    } else if (!active && _workTicker != null) {
      _stopWorkTicker();
    }
  }

  void _stopWorkTicker() {
    _workTicker?.cancel();
    _workTicker = null;
  }

  Future<void> _makeCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Failed to launch dialer: $e');
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open dialer for $phoneNumber'),
          backgroundColor: c.danger,
        ),
      );
    }
  }

  Future<void> _fetchRoutePoints() async {
    if (_isFetchingRoute) return;
    if (_assignedWorker?['latitude'] == null ||
        _assignedWorker?['longitude'] == null ||
        _jobDetails?['latitude'] == null ||
        _jobDetails?['longitude'] == null) {
      return;
    }
    final double jobLat = (_jobDetails!['latitude'] as num).toDouble();
    final double jobLng = (_jobDetails!['longitude'] as num).toDouble();
    final double workerLat = (_assignedWorker!['latitude'] as num).toDouble();
    final double workerLng = (_assignedWorker!['longitude'] as num).toDouble();

    _isFetchingRoute = true;
    try {
      final dio = ref.read(dioClientProvider).dio;
      final url =
          'https://router.project-osrm.org/route/v1/driving/$workerLng,$workerLat;$jobLng,$jobLat?overview=full&geometries=geojson';
      final response = await dio.get(url);
      if (response.statusCode == 200 && response.data != null) {
        final routes = response.data['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final geometry = routes[0]['geometry'] as Map<String, dynamic>?;
          if (geometry != null) {
            final coordinates = geometry['coordinates'] as List<dynamic>?;
            if (coordinates != null) {
              final List<LatLng> points = coordinates.map((coord) {
                final double lng = (coord[0] as num).toDouble();
                final double lat = (coord[1] as num).toDouble();
                return LatLng(lat, lng);
              }).toList();
              if (!mounted) return;
              setState(() {
                _routePoints = points;
              });
              _isFetchingRoute = false;
              return;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch road route from OSRM: $e');
    }
    _isFetchingRoute = false;
    if (!mounted) return;
    if (_routePoints.isEmpty) {
      setState(() {
        _routePoints = [LatLng(workerLat, workerLng), LatLng(jobLat, jobLng)];
      });
    }
  }

  Future<void> _fetchData({bool background = false}) async {
    if (!mounted) return;
    if (!background && _jobDetails == null) {
      setState(() {
        _isLoading = true;
      });
    }
    try {
      final dio = ref.read(dioClientProvider).dio;
      final user = ref.read(authProvider).user;

      final jobResponse = await dio.get('/jobs/detail/${widget.jobId}');
      final newJobDetails = jobResponse.data as Map<String, dynamic>?;

      final timelineResponse =
          await dio.get('/jobs/detail/${widget.jobId}/timeline');
      final newTimeline = timelineResponse.data as List<dynamic>;

      final status = newJobDetails?['status'] ?? 'OPEN';
      Map<String, dynamic>? newAssignedWorker;

      if (status != 'OPEN' && status != 'CANCELLED') {
        try {
          final workerResponse =
              await dio.get('/jobs/${widget.jobId}/assigned-worker');
          newAssignedWorker = workerResponse.data as Map<String, dynamic>?;
        } catch (_) {}
      }

      bool newHasReviewed = false;
      if (status == 'COMPLETED' && user?.id != null) {
        try {
          final checkRes = await dio.get(
            '/reviews/check',
            queryParameters: {'clientId': user!.id, 'jobId': widget.jobId},
          );
          newHasReviewed = checkRes.data['hasReviewed'] == true;
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _jobDetails = newJobDetails;
        _timeline = newTimeline;
        _assignedWorker = newAssignedWorker;
        _hasReviewed = newHasReviewed;
        _isLoading = false;
        _error = null;
      });

      _syncWorkTicker();

      final hasArrived = _isStepCompleted('WORKER_ARRIVED');
      final isEnRoute = _isStepCompleted('WORKER_EN_ROUTE') && !hasArrived;
      if (isEnRoute) {
        _fetchRoutePoints();
        if (_mapController != null &&
            _assignedWorker?['latitude'] != null &&
            _assignedWorker?['longitude'] != null &&
            _jobDetails?['latitude'] != null &&
            _jobDetails?['longitude'] != null) {
          final jobLatLng = LatLng(
            (_jobDetails!['latitude'] as num).toDouble(),
            (_jobDetails!['longitude'] as num).toDouble(),
          );
          final workerLatLng = LatLng(
            (_assignedWorker!['latitude'] as num).toDouble(),
            (_assignedWorker!['longitude'] as num).toDouble(),
          );

          final bounds = LatLngBounds(
            southwest: LatLng(
              jobLatLng.latitude < workerLatLng.latitude
                  ? jobLatLng.latitude
                  : workerLatLng.latitude,
              jobLatLng.longitude < workerLatLng.longitude
                  ? jobLatLng.longitude
                  : workerLatLng.longitude,
            ),
            northeast: LatLng(
              jobLatLng.latitude > workerLatLng.latitude
                  ? jobLatLng.latitude
                  : workerLatLng.latitude,
              jobLatLng.longitude > workerLatLng.longitude
                  ? jobLatLng.longitude
                  : workerLatLng.longitude,
            ),
          );
          _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
        }
      }
    } catch (e) {
      if (!mounted) return;
      if (!background) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _cancelJob() async {
    final c = context.sevaColors;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.cardBg,
        title: Text('Cancel job', style: TextStyle(color: c.textPrimary)),
        content: Text(
          'Are you sure you want to cancel this job? This action cannot be undone.',
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('No', style: TextStyle(color: c.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.danger,
              minimumSize: const Size(100, 40),
            ),
            child: const Text(
              'Yes, cancel',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.put('/jobs/${widget.jobId}/cancel');
      await _fetchData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Job cancelled'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to cancel job: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
      setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmArrival() async {
    setState(() => _isConfirmingArrival = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.put(
        '/jobs/detail/${widget.jobId}/timeline',
        queryParameters: {
          'status': 'WORKER_ARRIVED',
          'note': 'Arrival confirmed by customer',
        },
      );
      await _fetchData(background: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Worker arrival confirmed'),
          backgroundColor: context.sevaColors.positive,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to confirm arrival: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isConfirmingArrival = false);
    }
  }

  Future<void> _confirmPayment() async {
    setState(() => _isConfirmingPayment = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.post('/jobs/${widget.jobId}/confirm-payment');
      await _fetchData(background: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Payment confirmed'),
          backgroundColor: context.sevaColors.positive,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to confirm payment: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isConfirmingPayment = false);
    }
  }

  Future<void> _showComplaintDialog() async {
    final c = context.sevaColors;
    final controller = TextEditingController();
    final desc = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.cardBg,
        title: Text('File complaint', style: TextStyle(color: c.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your complaint will be reviewed by the admin team.',
                style: TextStyle(fontSize: 13, color: c.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: c.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Describe the issue in detail...',
                  hintStyle: TextStyle(color: c.textMuted),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx, text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              minimumSize: const Size(88, 40),
            ),
            child: const Text('Submit', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    controller.dispose();

    if (desc != null && desc.isNotEmpty && mounted) {
      await _submitComplaint(desc);
    }
  }

  Future<void> _submitComplaint(String description) async {
    setState(() => _isLoading = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.post(
        '/jobs/${widget.jobId}/complaint',
        data: {'description': description},
      );
      await _fetchData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Complaint filed'),
          backgroundColor: context.sevaColors.warning,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to file complaint: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
      setState(() => _isLoading = false);
    }
  }

  bool _isStepCompleted(String status) {
    return _timeline.any((t) => t['status'] == status);
  }

  DateTime? _getStepDateTime(String status) {
    final entry =
        _timeline.firstWhere((t) => t['status'] == status, orElse: () => null);
    if (entry == null || entry['updatedAt'] == null) return null;
    try {
      return DateTime.parse(entry['updatedAt'].toString());
    } catch (_) {
      return null;
    }
  }

  String _getStepTime(String status) {
    final dt = _getStepDateTime(status);
    if (dt == null) return '';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatElapsed(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final hours = safe.inHours.toString().padLeft(2, '0');
    final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: SevaAppBar(
          title: 'Job timeline',
          showBack: true,
          onBack: () {
            ref.invalidate(clientJobsProvider);
            context.go('/client/jobs');
          },
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SevaSkeleton(height: 120, radius: AppTheme.radiusCard),
              const SizedBox(height: 14),
              const SevaSkeleton(height: 220, radius: AppTheme.radiusCard),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: SevaAppBar(
          title: 'Job timeline',
          showBack: true,
          onBack: () {
            ref.invalidate(clientJobsProvider);
            context.go('/client/jobs');
          },
        ),
        body: SevaEmptyState(
          icon: LucideIcons.alertTriangle,
          title: 'Error loading timeline',
          message: _error,
          actionLabel: 'Retry',
          onAction: _fetchData,
        ),
      );
    }

    final jobTitle = (_jobDetails?['title'] ?? 'Job timeline').toString();
    final jobStatus = (_jobDetails?['status'] ?? 'ASSIGNED').toString();
    final clientConfirmed = _jobDetails?['clientPaymentConfirmed'] == true;
    final workerConfirmed = _jobDetails?['workerPaymentConfirmed'] == true;

    final hasArrived = _isStepCompleted('WORKER_ARRIVED');
    final isStarted = _isStepCompleted('JOB_STARTED');
    final isDone = _isStepCompleted('JOB_DONE');
    final isCancelled = jobStatus == 'CANCELLED';
    final isEnRoute = _isStepCompleted('WORKER_EN_ROUTE') && !hasArrived;

    final hasJobCoords = _jobDetails?['latitude'] != null &&
        _jobDetails?['longitude'] != null;
    final hasWorkerCoords = _assignedWorker?['latitude'] != null &&
        _assignedWorker?['longitude'] != null;

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: jobTitle,
        subtitle: _assignedWorker != null
            ? ((_assignedWorker!['user'] as Map?)?['fullName'] ?? '').toString()
            : null,
        showBack: true,
        onBack: () {
          ref.invalidate(clientJobsProvider);
          context.go('/client/jobs');
        },
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isEnRoute && hasJobCoords && hasWorkerCoords) ...[
              _buildEnRouteMapSection(c),
              const SizedBox(height: 14),
            ] else if (hasArrived && !isCancelled) ...[
              _buildArrivedMapStrip(c, hasJobCoords: hasJobCoords),
              const SizedBox(height: 14),
            ],
            if (hasArrived && !isDone && !isCancelled) ...[
              _buildOnsiteWorkTimerCard(c, isStarted: isStarted),
              const SizedBox(height: 14),
            ],
            if (_assignedWorker != null) ...[
              _buildWorkerCard(c),
              const SizedBox(height: 14),
            ],
            _buildStepperCard(c),
            const SizedBox(height: 14),
            if (isDone) ...[
              _buildPaymentStatusCard(c, clientConfirmed, workerConfirmed),
              const SizedBox(height: 14),
            ],
            _buildActions(c, jobStatus, isEnRoute, hasArrived, isDone),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildEnRouteMapSection(SevaLinkColors c) {
    final jobLatLng = LatLng(
      (_jobDetails!['latitude'] as num).toDouble(),
      (_jobDetails!['longitude'] as num).toDouble(),
    );
    final workerLatLng = LatLng(
      (_assignedWorker!['latitude'] as num).toDouble(),
      (_assignedWorker!['longitude'] as num).toDouble(),
    );
    final distLabel = DistanceHelper.formatDistanceKm(
      jobLatLng.latitude,
      jobLatLng.longitude,
      workerLatLng.latitude,
      workerLatLng.longitude,
    );

    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: c.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(target: jobLatLng, zoom: 13),
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (ctrl) {
                _mapController = ctrl;
                final bounds = LatLngBounds(
                  southwest: LatLng(
                    jobLatLng.latitude < workerLatLng.latitude
                        ? jobLatLng.latitude
                        : workerLatLng.latitude,
                    jobLatLng.longitude < workerLatLng.longitude
                        ? jobLatLng.longitude
                        : workerLatLng.longitude,
                  ),
                  northeast: LatLng(
                    jobLatLng.latitude > workerLatLng.latitude
                        ? jobLatLng.latitude
                        : workerLatLng.latitude,
                    jobLatLng.longitude > workerLatLng.longitude
                        ? jobLatLng.longitude
                        : workerLatLng.longitude,
                  ),
                );
                _mapController!
                    .animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
              },
              markers: {
                Marker(
                  markerId: const MarkerId('job'),
                  position: jobLatLng,
                  infoWindow: const InfoWindow(title: 'Job location'),
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueOrange,
                  ),
                ),
                Marker(
                  markerId: const MarkerId('worker'),
                  position: workerLatLng,
                  infoWindow: const InfoWindow(title: 'Worker live location'),
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure,
                  ),
                ),
              },
              polylines: {
                Polyline(
                  polylineId: const PolylineId('route'),
                  points: _routePoints.isNotEmpty
                      ? _routePoints
                      : [jobLatLng, workerLatLng],
                  color: AppTheme.primaryColor,
                  width: 4,
                ),
              },
            ),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.cardBg.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.navigation, size: 13, color: c.accent),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          distLabel != null
                              ? 'En route • $distLabel away'
                              : 'Specialist en route',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabularFigures,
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
      ),
    );
  }

  Widget _buildArrivedMapStrip(
    SevaLinkColors c, {
    required bool hasJobCoords,
  }) {
    final double targetHeight = _mapExpanded ? 220 : 96;
    final rawLocation = (_jobDetails?['locationName'] ?? '').toString();
    final shortArea = getApproximateLocation(rawLocation);
    final locationLabel = shortArea.isNotEmpty
        ? shortArea
        : (rawLocation.isNotEmpty ? rawLocation : 'Pinned service location');

    final LatLng jobLatLng = hasJobCoords
        ? LatLng(
            (_jobDetails!['latitude'] as num).toDouble(),
            (_jobDetails!['longitude'] as num).toDouble(),
          )
        : const LatLng(6.9271, 79.8612);

    return AnimatedContainer(
      duration: SevaMotion.enter,
      curve: SevaMotion.easeOut,
      height: targetHeight,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: c.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasJobCoords)
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: jobLatLng,
                  zoom: 15,
                ),
                liteModeEnabled: !_mapExpanded,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                scrollGesturesEnabled: _mapExpanded,
                zoomGesturesEnabled: _mapExpanded,
                markers: {
                  Marker(
                    markerId: const MarkerId('job_pinned'),
                    position: jobLatLng,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueOrange,
                    ),
                  ),
                },
              )
            else
              Container(
                color: c.cardBg2,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusControl,
                        ),
                      ),
                      child: Icon(LucideIcons.mapPin, color: c.accent, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        locationLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Location strip overlay pill + Expand map toggle
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.cardBg.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.mapPin, size: 13, color: c.accent),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              locationLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SevaTapScale(
                    onTap: () => setState(() => _mapExpanded = !_mapExpanded),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.cardBg.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _mapExpanded
                                ? LucideIcons.minimize2
                                : LucideIcons.maximize2,
                            size: 13,
                            color: c.accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _mapExpanded ? 'Collapse' : 'Expand map',
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnsiteWorkTimerCard(
    SevaLinkColors c, {
    required bool isStarted,
  }) {
    final startedAt = _getStepDateTime('JOB_STARTED');
    final elapsed = startedAt != null ? _now.difference(startedAt) : Duration.zero;

    return SevaCard(
      color: c.cardBg,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const SevaIllustration.onsiteWork(
            width: 78,
            height: 78,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SevaStatusBadge(
                  label: isStarted ? 'Work in progress' : 'On site',
                  tone: isStarted
                      ? SevaStatusTone.positive
                      : SevaStatusTone.warning,
                  icon: isStarted ? LucideIcons.wrench : LucideIcons.mapPin,
                ),
                const SizedBox(height: 8),
                Text(
                  isStarted
                      ? _formatElapsed(elapsed)
                      : 'Arrived at location',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isStarted
                      ? AppTheme.monoTextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        )
                      : TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                ),
                const SizedBox(height: 2),
                Text(
                  isStarted
                      ? 'Active onsite work timer'
                      : 'Waiting for work to begin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkerCard(SevaLinkColors c) {
    final user = (_assignedWorker!['user'] as Map?) ?? {};
    final name = (user['fullName'] ?? 'Worker').toString();
    final phone = (user['phoneNumber'] ?? '').toString();
    final rating = (_assignedWorker!['rating'] as num?)?.toDouble() ?? 5.0;
    final budgetMin = _jobDetails?['budgetMin'] as num?;
    final budgetMax = _jobDetails?['budgetMax'] as num?;

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SevaAvatar(name: name, radius: 24, verified: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.star, color: c.warning, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          rating.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: c.cardBg2,
                shape: BoxShape.circle,
                border: Border.all(color: c.border),
              ),
              child: IconButton(
                tooltip: 'Call worker',
                icon: Icon(LucideIcons.phone, color: c.textPrimary, size: 18),
                onPressed: () => _makeCall(phone),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: c.accentSoft,
              shape: BoxShape.circle,
              border: Border.all(color: c.accent.withValues(alpha: 0.3)),
            ),
            child: IconButton(
              tooltip: 'Message worker',
              icon: Icon(LucideIcons.messageSquare, color: c.accent, size: 18),
              onPressed: () {
                final userId = (user['id'] as num?)?.toInt() ?? 0;
                if (userId != 0) {
                  context.push(
                    '/client/chat/$userId',
                    extra: {
                      'name': name,
                      'jobTitle': _jobDetails?['title'],
                      'jobBudget': budgetMin != null
                          ? '${SevaCurrency.formatLkr(budgetMin)} – ${SevaCurrency.formatLkr(budgetMax ?? budgetMin)}'
                          : null,
                    },
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperCard(SevaLinkColors c) {
    final steps = [
      {
        'status': 'JOB_POSTED',
        'label': 'Job posted',
        'desc': 'Job successfully posted',
      },
      {
        'status': 'QUOTE_RECEIVED',
        'label': 'Quotes received',
        'desc': 'Received worker bids',
      },
      {
        'status': 'QUOTE_ACCEPTED',
        'label': 'Worker assigned',
        'desc': 'Worker assigned and details shared',
      },
      {
        'status': 'WORKER_EN_ROUTE',
        'label': 'Worker en route',
        'desc': 'Worker on the way',
      },
      {
        'status': 'WORKER_ARRIVED',
        'label': 'Worker arrived',
        'desc': 'Worker arrived at location',
      },
      {
        'status': 'JOB_STARTED',
        'label': 'Job started',
        'desc': 'Work is in progress',
      },
      {
        'status': 'JOB_DONE',
        'label': 'Job done',
        'desc': 'Job marked done by worker',
      },
      {
        'status': 'PAYMENT_DONE',
        'label': 'Completed',
        'desc': 'Payment confirmed and completed',
      },
    ];

    return SevaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Job milestones',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Text(
                '${steps.where((s) => _isStepCompleted(s['status']!)).length}/8',
                style: AppTheme.monoTextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: steps.length,
            itemBuilder: (ctx, i) {
              final step = steps[i];
              final isCompleted = _isStepCompleted(step['status']!);
              final time = _getStepTime(step['status']!);
              final isLast = i == steps.length - 1;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isCompleted ? c.positive : c.border,
                        ),
                        child: isCompleted
                            ? const Icon(
                                LucideIcons.check,
                                size: 12,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      if (!isLast)
                        Container(
                          width: 2,
                          height: 36,
                          color: isCompleted ? c.positive : c.border,
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step['label']!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: isCompleted
                                        ? c.textPrimary
                                        : c.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  step['desc']!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isCompleted
                                        ? c.textSecondary
                                        : c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (time.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              time,
                              style: AppTheme.monoTextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStatusCard(
    SevaLinkColors c,
    bool clientConfirmed,
    bool workerConfirmed,
  ) {
    final bothConfirmed = clientConfirmed && workerConfirmed;
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.shieldCheck,
                size: 18,
                color: bothConfirmed ? c.positive : c.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dual-confirmed payment protection',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildConfirmationStatusRow(
                  c,
                  'Client confirmed',
                  clientConfirmed,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildConfirmationStatusRow(
                  c,
                  'Worker confirmed',
                  workerConfirmed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationStatusRow(
    SevaLinkColors c,
    String label,
    bool confirmed,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: confirmed ? c.positiveBg : c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(
          color: confirmed ? c.positive.withValues(alpha: 0.3) : c.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            confirmed ? LucideIcons.checkCircle2 : LucideIcons.circle,
            color: confirmed ? c.positive : c.textMuted,
            size: 16,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: confirmed ? c.positive : c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(
    SevaLinkColors c,
    String status,
    bool isEnRoute,
    bool hasArrived,
    bool isDone,
  ) {
    final isCancelled = status == 'CANCELLED';
    final isCompleted = status == 'COMPLETED';

    if (isCancelled) return const SizedBox.shrink();

    if (isCompleted) {
      final workerId = (_assignedWorker?['id'] as num?)?.toInt();
      final workerName =
          (_assignedWorker?['user'] as Map?)?['fullName'] as String?;
      if (_hasReviewed) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          decoration: BoxDecoration(
            color: c.positiveBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            border: Border.all(color: c.positive.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.checkCircle2, color: c.positive, size: 20),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Review submitted',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.positive,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return SevaButton(
        label: 'Rate and review worker',
        icon: LucideIcons.star,
        onPressed: workerId == null
            ? null
            : () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RateWorkerScreen(
                      workerId: workerId,
                      jobId: widget.jobId,
                      workerName: workerName,
                    ),
                  ),
                );
                if (mounted) _fetchData(background: true);
              },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isEnRoute)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SevaHoldButton(
              label: 'Hold to confirm worker arrival',
              holdingLabel: 'Keep holding to confirm...',
              icon: LucideIcons.mapPin,
              loading: _isConfirmingArrival,
              onConfirmed: _confirmArrival,
            ),
          ),
        if (isDone && _jobDetails?['clientPaymentConfirmed'] != true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SevaHoldButton(
              label: 'Hold to confirm payment',
              holdingLabel: 'Keep holding to release...',
              icon: LucideIcons.shieldCheck,
              fillColor: c.positive,
              loading: _isConfirmingPayment,
              onConfirmed: _confirmPayment,
            ),
          ),
        if (!hasArrived)
          SevaButton(
            label: 'Cancel job',
            icon: LucideIcons.x,
            variant: SevaButtonVariant.danger,
            onPressed: _cancelJob,
          ),
        if (hasArrived)
          SevaButton(
            label: 'File complaint',
            icon: LucideIcons.alertTriangle,
            variant: SevaButtonVariant.secondary,
            onPressed: _showComplaintDialog,
          ),
      ],
    );
  }
}

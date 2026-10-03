import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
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
import '../../../providers/worker_feed_provider.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class WorkerJobTimelineScreen extends ConsumerStatefulWidget {
  final int jobId;
  const WorkerJobTimelineScreen({super.key, required this.jobId});

  @override
  ConsumerState<WorkerJobTimelineScreen> createState() =>
      _WorkerJobTimelineScreenState();
}

class _WorkerJobTimelineScreenState
    extends ConsumerState<WorkerJobTimelineScreen> {
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;
  Map<String, dynamic>? _jobDetails;
  List<dynamic> _timeline = [];

  StreamSubscription<Position>? _positionSubscription;
  LatLng? _workerLatLng;
  GoogleMapController? _mapController;
  bool _isEnRoute = false;
  List<LatLng> _routePoints = [];
  bool _isFetchingRoute = false;
  bool _mapExpanded = false;

  Timer? _pollingTimer;
  Timer? _workTicker;
  DateTime _now = DateTime.now();
  int? _workerId;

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
    _stopLocationTracking();
    _mapController?.dispose();
    _mapController = null;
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
    final active =
        _isStepCompleted('JOB_STARTED') && !_isStepCompleted('JOB_DONE');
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

  Future<void> _fetchData({bool background = false}) async {
    if (!mounted) return;
    if (!background && _jobDetails == null) {
      setState(() => _isLoading = true);
    }
    try {
      final dio = ref.read(dioClientProvider).dio;

      if (_workerId == null) {
        try {
          final profileRes = await dio.get('/workers/me');
          if (profileRes.data is Map) {
            _workerId = (profileRes.data['id'] as num?)?.toInt();
          }
        } catch (e) {
          debugPrint('Failed to fetch workerId from /workers/me: $e');
        }
      }

      final jobResponse = await dio.get('/jobs/detail/${widget.jobId}');
      final newJobDetails = jobResponse.data as Map<String, dynamic>?;

      final timelineResponse =
          await dio.get('/jobs/detail/${widget.jobId}/timeline');
      final newTimeline =
          timelineResponse.data is List ? timelineResponse.data as List : [];

      if (!mounted) return;

      final hasArrived =
          newTimeline.any((t) => t['status'] == 'WORKER_ARRIVED');
      final enRoute =
          newTimeline.any((t) => t['status'] == 'WORKER_EN_ROUTE') &&
              !hasArrived;

      setState(() {
        _jobDetails = newJobDetails;
        _timeline = newTimeline;
        _isLoading = false;
        _error = null;
        _isEnRoute = enRoute;
      });
      _syncWorkTicker();

      if (enRoute) {
        if (_positionSubscription == null) {
          _startLocationTracking();
        } else {
          _fetchRoutePoints();
        }
      } else {
        _stopLocationTracking();
      }

      final jobStatus = newJobDetails?['status'] ?? '';
      if (jobStatus == 'COMPLETED') {
        ref.read(workerJobsListProvider.notifier).loadJobs();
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

  Future<void> _startLocationTracking() async {
    _positionSubscription?.cancel();

    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return;
        }
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      _updateLiveLocation(pos.latitude, pos.longitude);
    } catch (e) {
      debugPrint('Failed to get current location immediately: $e');
    }

    if (!mounted) return;
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) {
      if (!mounted) return;
      _updateLiveLocation(position.latitude, position.longitude);
    });
  }

  void _stopLocationTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  Future<void> _fetchRoutePoints() async {
    if (_isFetchingRoute) return;
    if (_workerLatLng == null ||
        _jobDetails?['latitude'] == null ||
        _jobDetails?['longitude'] == null) {
      return;
    }
    final double jobLat = (_jobDetails!['latitude'] as num).toDouble();
    final double jobLng = (_jobDetails!['longitude'] as num).toDouble();
    final double workerLat = _workerLatLng!.latitude;
    final double workerLng = _workerLatLng!.longitude;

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
              if (mounted) {
                setState(() => _routePoints = points);
              }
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
    if (mounted && _routePoints.isEmpty) {
      setState(() {
        _routePoints = [LatLng(workerLat, workerLng), LatLng(jobLat, jobLng)];
      });
    }
  }

  Future<void> _makeCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open dialer for $phoneNumber'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    }
  }

  Future<void> _updateLiveLocation(double lat, double lng) async {
    if (!mounted) return;
    setState(() {
      _workerLatLng = LatLng(lat, lng);
    });
    _fetchRoutePoints();

    try {
      final dio = ref.read(dioClientProvider).dio;
      final workerId =
          _workerId ?? ref.read(workerFeedProvider).stats.workerId;
      if (workerId != null) {
        await dio.put(
          '/workers/$workerId/location',
          queryParameters: {'latitude': lat, 'longitude': lng},
        );
      }
    } catch (e) {
      debugPrint('Failed to upload location: $e');
    }

    if (!mounted) return;
    if (_jobDetails?['latitude'] != null && _jobDetails?['longitude'] != null) {
      final jobLat = (_jobDetails!['latitude'] as num).toDouble();
      final jobLng = (_jobDetails!['longitude'] as num).toDouble();

      final distance = Geolocator.distanceBetween(lat, lng, jobLat, jobLng);
      if (distance < 100) {
        _stopLocationTracking();
        _updateTimelineStatus(
          'WORKER_ARRIVED',
          'Worker arrived at job location (Geofenced Auto Arrival)',
        );
      }
    }
  }

  Future<void> _updateTimelineStatus(String status, String note) async {
    if (!mounted || _isMutating) return;
    setState(() => _isMutating = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.put(
        '/jobs/detail/${widget.jobId}/timeline',
        queryParameters: {'status': status, 'note': note},
      );
      await _fetchData(background: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update status: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _cancelJob() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel job'),
        content: const Text(
          'Are you sure you want to cancel this job? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.sevaColors.danger,
              minimumSize: const Size(88, 40),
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

    setState(() => _isMutating = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.put('/jobs/${widget.jobId}/cancel');
      await _fetchData(background: true);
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
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmPayment() async {
    if (!mounted || _isMutating) return;
    setState(() => _isMutating = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.post('/jobs/${widget.jobId}/confirm-payment');
      await _fetchData(background: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Payment receipt confirmed'),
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
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _showComplaintDialog() async {
    final controller = TextEditingController();
    try {
      final desc = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('File complaint'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Describe the issue in detail. Our support team will review it.',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.sevaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Describe issue here...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(ctx, text);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                minimumSize: const Size(88, 40),
              ),
              child: const Text(
                'Submit',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );

      if (desc != null && desc.isNotEmpty && mounted) {
        await _submitComplaint(desc);
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _submitComplaint(String description) async {
    if (!mounted) return;
    setState(() => _isMutating = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.post(
        '/jobs/${widget.jobId}/complaint',
        data: {'description': description},
      );
      await _fetchData(background: true);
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
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _launchDirections() async {
    final hasCoords =
        _jobDetails?['latitude'] != null && _jobDetails?['longitude'] != null;
    final locationName = (_jobDetails?['locationName'] ?? '').toString().trim();

    if (!hasCoords && locationName.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No location available for directions')),
      );
      return;
    }

    if (hasCoords) {
      final double destLat = (_jobDetails!['latitude'] as num).toDouble();
      final double destLng = (_jobDetails!['longitude'] as num).toDouble();
      final Uri navUri = Uri.parse('google.navigation:q=$destLat,$destLng');
      try {
        if (await canLaunchUrl(navUri)) {
          await launchUrl(navUri, mode: LaunchMode.externalApplication);
          return;
        }
        final webUri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$destLat,$destLng',
        );
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
        return;
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open Maps: $e')),
        );
        return;
      }
    }

    final fallbackUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(locationName)}',
    );
    try {
      await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Maps: $e')),
      );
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
        appBar: const SevaAppBar(title: 'Job timeline', showBack: true),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: const [
              SevaSkeleton(height: 112, radius: AppTheme.radiusCard),
              SizedBox(height: 14),
              SevaSkeleton(height: 220, radius: AppTheme.radiusCard),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: const SevaAppBar(title: 'Job timeline', showBack: true),
        body: SevaEmptyState(
          icon: LucideIcons.alertCircle,
          title: 'Error loading details',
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

    final isAssigned = _isStepCompleted('QUOTE_ACCEPTED') &&
        !_isStepCompleted('WORKER_EN_ROUTE');
    final hasArrived = _isStepCompleted('WORKER_ARRIVED');
    final isStarted = _isStepCompleted('JOB_STARTED');
    final isDone = _isStepCompleted('JOB_DONE');
    final isCancelled = jobStatus == 'CANCELLED';

    final hasJobCoords = _jobDetails?['latitude'] != null &&
        _jobDetails?['longitude'] != null;
    final hasLocationText =
        (_jobDetails?['locationName'] ?? '').toString().trim().isNotEmpty;

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: jobTitle,
        subtitle: (_jobDetails?['client'] as Map?)?['fullName']?.toString(),
        showBack: true,
        onBack: () {
          ref.read(workerJobsListProvider.notifier).loadJobs();
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            context.go('/worker/home');
          }
        },
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isEnRoute && _workerLatLng != null && hasJobCoords) ...[
              _buildEnRouteMapSection(c),
              const SizedBox(height: 12),
            ] else if (hasArrived && !isCancelled) ...[
              _buildArrivedMapStrip(c, hasJobCoords: hasJobCoords),
              const SizedBox(height: 14),
            ],
            if (hasArrived && !isDone && !isCancelled) ...[
              _buildOnsiteWorkCard(c, isStarted: isStarted),
              const SizedBox(height: 14),
            ],
            if (!isCancelled &&
                jobStatus != 'COMPLETED' &&
                (hasJobCoords || hasLocationText)) ...[
              SevaButton(
                label: 'Directions',
                icon: LucideIcons.navigation,
                variant: _isEnRoute
                    ? SevaButtonVariant.primary
                    : SevaButtonVariant.secondary,
                height: 44,
                onPressed: _launchDirections,
              ),
              const SizedBox(height: 14),
            ],
            _buildJobSummaryCard(c),
            const SizedBox(height: 14),
            _buildStepperCard(c),
            const SizedBox(height: 14),
            if (isDone) ...[
              _buildPaymentStatusCard(c, clientConfirmed, workerConfirmed),
              const SizedBox(height: 14),
            ],
            _buildActions(
              c,
              jobStatus,
              isAssigned,
              hasArrived,
              isStarted,
              isDone,
            ),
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
    final workerLatLng = _workerLatLng!;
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
              initialCameraPosition:
                  CameraPosition(target: workerLatLng, zoom: 13),
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (ctrl) {
                if (!mounted) {
                  ctrl.dispose();
                  return;
                }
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
                _mapController
                    ?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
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
                  infoWindow: const InfoWindow(title: 'My live location'),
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
                              ? 'En route · $distLabel away'
                              : 'En route to job',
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
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusControl,
                          ),
                        ),
                        child: Icon(
                          LucideIcons.mapPin,
                          color: c.accent,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rawLocation.isNotEmpty
                              ? rawLocation
                              : 'Service location pinned',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
                  if (hasJobCoords) ...[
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnsiteWorkCard(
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
            width: 74,
            height: 74,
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
                      : 'Arrived at site',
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
                      ? 'Active on-site timer'
                      : 'Tap Start job when you begin work',
                  maxLines: 2,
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

  Widget _buildJobSummaryCard(SevaLinkColors c) {
    final client = _jobDetails?['client'] as Map? ?? {};
    final clientName = (client['fullName'] ?? 'Client').toString();
    final clientPhone = (client['phoneNumber'] ?? '').toString();
    final locationName = (_jobDetails?['locationName'] ?? '').toString();
    final budgetMin = (_jobDetails?['budgetMin'] as num?)?.toDouble();
    final budgetMax = (_jobDetails?['budgetMax'] as num?)?.toDouble();

    return SevaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SevaAvatar(name: clientName, radius: 22, verified: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: c.textPrimary,
                      ),
                    ),
                    if (locationName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        locationName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (clientPhone.isNotEmpty) ...[
                const SizedBox(width: 8),
                SevaTapScale(
                  onTap: () => _makeCall(clientPhone),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.cardBg2,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.border),
                    ),
                    child: Icon(
                      LucideIcons.phone,
                      color: c.textPrimary,
                      size: 17,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              SevaTapScale(
                onTap: () {
                  final clientId = (client['id'] as num?)?.toInt() ?? 0;
                  if (clientId != 0) {
                    context.push(
                      '/worker/chat/$clientId',
                      extra: {
                        'name': clientName,
                        'jobTitle': _jobDetails?['title'],
                        'jobBudget': budgetMin != null && budgetMax != null
                            ? '${SevaCurrency.formatLkr(budgetMin)} – ${SevaCurrency.formatLkr(budgetMax)}'
                            : null,
                      },
                    );
                  }
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c.accent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Icon(
                    LucideIcons.messageSquare,
                    color: c.accent,
                    size: 17,
                  ),
                ),
              ),
            ],
          ),
          if (budgetMin != null && budgetMax != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(LucideIcons.wallet, size: 14, color: c.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Budget: ${SevaCurrency.formatLkr(budgetMin)} – ${SevaCurrency.formatLkr(budgetMax)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepperCard(SevaLinkColors c) {
    final steps = [
      {'status': 'JOB_POSTED', 'label': 'Job posted', 'desc': 'Job posted by client'},
      {'status': 'QUOTE_RECEIVED', 'label': 'Quotes received', 'desc': 'Specialist bids submitted'},
      {'status': 'QUOTE_ACCEPTED', 'label': 'Worker assigned', 'desc': 'Quote accepted and assigned'},
      {'status': 'WORKER_EN_ROUTE', 'label': 'Worker en route', 'desc': 'Travelling to site'},
      {'status': 'WORKER_ARRIVED', 'label': 'Worker arrived', 'desc': 'Arrived at service location'},
      {'status': 'JOB_STARTED', 'label': 'Job started', 'desc': 'On-site work in progress'},
      {'status': 'JOB_DONE', 'label': 'Job done', 'desc': 'Marked finished by specialist'},
      {'status': 'PAYMENT_DONE', 'label': 'Completed', 'desc': 'Dual payment confirmed'},
    ];

    final completedSteps =
        steps.where((s) => _isStepCompleted(s['status']!)).length;

    return SevaCard(
      padding: const EdgeInsets.all(16),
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
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Text(
                '$completedSteps/8',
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
    bool isAssigned,
    bool hasArrived,
    bool isStarted,
    bool isDone,
  ) {
    final isCancelled = status == 'CANCELLED';
    final isCompleted = status == 'COMPLETED';

    if (isCancelled || isCompleted) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isAssigned)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SevaButton(
              label: 'Start journey (en route)',
              icon: LucideIcons.navigation,
              loading: _isMutating,
              onPressed: () => _updateTimelineStatus(
                'WORKER_EN_ROUTE',
                'Worker started journey',
              ),
            ),
          ),
        if (_isEnRoute)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SevaHoldButton(
              label: 'Hold to confirm arrival',
              holdingLabel: 'Keep holding to confirm...',
              icon: LucideIcons.mapPin,
              loading: _isMutating,
              onConfirmed: () {
                _stopLocationTracking();
                _updateTimelineStatus(
                  'WORKER_ARRIVED',
                  'Worker arrived at location (Manual Arrive)',
                );
              },
            ),
          ),
        if (hasArrived && !isStarted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SevaButton(
              label: 'Start job',
              icon: LucideIcons.play,
              loading: _isMutating,
              onPressed: () => _updateTimelineStatus(
                'JOB_STARTED',
                'Worker started the job',
              ),
            ),
          ),
        if (isStarted && !isDone)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SevaHoldButton(
              label: 'Hold to finish job',
              holdingLabel: 'Keep holding to complete...',
              icon: LucideIcons.checkCircle2,
              fillColor: c.positive,
              loading: _isMutating,
              onConfirmed: () => _updateTimelineStatus(
                'JOB_DONE',
                'Worker finished the job',
              ),
            ),
          ),
        if (isDone && _jobDetails?['workerPaymentConfirmed'] != true)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SevaHoldButton(
              label: 'Hold to confirm payment received',
              holdingLabel: 'Keep holding to confirm...',
              icon: LucideIcons.shieldCheck,
              fillColor: c.positive,
              loading: _isMutating,
              onConfirmed: _confirmPayment,
            ),
          ),
        if (!hasArrived)
          SevaButton(
            label: 'Cancel job',
            icon: LucideIcons.x,
            variant: SevaButtonVariant.danger,
            onPressed: _isMutating ? null : _cancelJob,
          ),
        if (hasArrived)
          SevaButton(
            label: 'File complaint',
            icon: LucideIcons.alertTriangle,
            variant: SevaButtonVariant.secondary,
            onPressed: _isMutating ? null : _showComplaintDialog,
          ),
      ],
    );
  }
}

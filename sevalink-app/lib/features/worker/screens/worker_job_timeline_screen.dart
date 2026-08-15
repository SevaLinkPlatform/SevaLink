import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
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
  String? _error;
  Map<String, dynamic>? _jobDetails;
  List<dynamic> _timeline = [];

  StreamSubscription<Position>? _positionSubscription;
  LatLng? _workerLatLng;
  GoogleMapController? _mapController;
  bool _isEnRoute = false;
  List<LatLng> _routePoints = [];
  bool _isFetchingRoute = false;

  Timer? _pollingTimer;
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
          _workerId = profileRes.data['id'];
        } catch (e) {
          debugPrint('Failed to fetch workerId from /workers/me: $e');
        }
      }

      final jobResponse = await dio.get('/jobs/detail/${widget.jobId}');
      final newJobDetails = jobResponse.data;

      final timelineResponse =
          await dio.get('/jobs/detail/${widget.jobId}/timeline');
      final newTimeline = timelineResponse.data;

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

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
    }

    try {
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
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      }
    } catch (e) {
      debugPrint('Failed to launch dialer: $e');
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
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.put(
        '/jobs/detail/${widget.jobId}/timeline',
        queryParameters: {'status': status, 'note': note},
      );
      await _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update status: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
      setState(() => _isLoading = false);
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
          content: const Text('Job cancelled successfully'),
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

  Future<void> _confirmPayment() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final dio = ref.read(dioClientProvider).dio;
      await dio.post('/jobs/${widget.jobId}/confirm-payment');
      await _fetchData();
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
      setState(() => _isLoading = false);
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
                  'Describe the issue in detail. The admin panel will review it.',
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
          content: const Text('Complaint filed successfully.'),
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

  Future<void> _launchExternalMapNavigation() async {
    if (_jobDetails?['latitude'] == null || _jobDetails?['longitude'] == null) {
      return;
    }
    final double destLat = (_jobDetails!['latitude'] as num).toDouble();
    final double destLng = (_jobDetails!['longitude'] as num).toDouble();

    final Uri uri = Uri.parse('google.navigation:q=$destLat,$destLng');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        final webUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$destLat,$destLng',
        );
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open map navigation: $e')),
      );
    }
  }

  bool _isStepCompleted(String status) {
    return _timeline.any((t) => t['status'] == status);
  }

  String _getStepTime(String status) {
    final entry =
        _timeline.firstWhere((t) => t['status'] == status, orElse: () => null);
    if (entry == null || entry['updatedAt'] == null) return '';
    try {
      final dt = DateTime.parse(entry['updatedAt']);
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: const SevaAppBar(title: 'Job timeline', showBack: true),
        body: Center(child: CircularProgressIndicator(color: c.accent)),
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

    final jobTitle = _jobDetails?['title'] ?? 'Job navigation';
    final jobStatus = _jobDetails?['status'] ?? 'ASSIGNED';
    final clientConfirmed = _jobDetails?['clientPaymentConfirmed'] ?? false;
    final workerConfirmed = _jobDetails?['workerPaymentConfirmed'] ?? false;

    final isAssigned = _isStepCompleted('QUOTE_ACCEPTED') &&
        !_isStepCompleted('WORKER_EN_ROUTE');
    final hasArrived = _isStepCompleted('WORKER_ARRIVED');
    final isStarted = _isStepCompleted('JOB_STARTED');
    final isDone = _isStepCompleted('JOB_DONE');

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: jobTitle,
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
            if (_isEnRoute &&
                _workerLatLng != null &&
                _jobDetails?['latitude'] != null &&
                _jobDetails?['longitude'] != null) ...[
              _buildLiveMapSection(c),
              const SizedBox(height: 12),
              SevaButton(
                label: 'Navigate in Google Maps app',
                icon: LucideIcons.navigation,
                onPressed: _launchExternalMapNavigation,
              ),
              const SizedBox(height: 16),
            ],
            _buildJobSummaryCard(c),
            const SizedBox(height: 16),
            _buildStepperCard(c),
            const SizedBox(height: 16),
            if (isDone) ...[
              _buildPaymentStatusCard(c, clientConfirmed, workerConfirmed),
              const SizedBox(height: 16),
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

  Widget _buildLiveMapSection(SevaLinkColors c) {
    final jobLatLng = LatLng(
      (_jobDetails!['latitude'] as num).toDouble(),
      (_jobDetails!['longitude'] as num).toDouble(),
    );
    final workerLatLng = _workerLatLng!;

    return Container(
      height: 240,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: workerLatLng, zoom: 13),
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
          _mapController?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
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
    );
  }

  Widget _buildJobSummaryCard(SevaLinkColors c) {
    final client = _jobDetails?['client'] ?? {};
    final clientName = client['fullName'] ?? 'Client';
    final clientPhone = client['phoneNumber'] ?? '';
    final locationName = _jobDetails?['locationName'] ?? '';

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Job information',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(LucideIcons.user, color: c.accent, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        clientName,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                          color: c.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(LucideIcons.mapPin, color: c.accent, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        locationName,
                        style: TextStyle(color: c.textSecondary, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (clientPhone.isNotEmpty) ...[
            const SizedBox(width: 10),
            Container(
              decoration: BoxDecoration(
                color: c.cardBg2,
                shape: BoxShape.circle,
                border: Border.all(color: c.border),
              ),
              child: IconButton(
                icon: Icon(LucideIcons.phone, color: c.textPrimary, size: 18),
                onPressed: () => _makeCall(clientPhone),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: c.accentSoft,
              shape: BoxShape.circle,
              border: Border.all(color: c.accent.withValues(alpha: 0.25)),
            ),
            child: IconButton(
              icon: Icon(LucideIcons.messageSquare, color: c.accent, size: 18),
              onPressed: () {
                final clientId = client['id'] ?? 0;
                if (clientId != 0) {
                  context.push(
                    '/worker/chat/$clientId',
                    extra: {
                      'name': clientName,
                      'jobTitle': _jobDetails?['title'],
                      'jobBudget': _jobDetails?['budgetMin'] != null
                          ? 'Rs. ${_jobDetails!['budgetMin']} - ${_jobDetails!['budgetMax']}'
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
      {'status': 'JOB_POSTED', 'label': 'Job posted', 'desc': 'Job successfully posted'},
      {'status': 'QUOTE_RECEIVED', 'label': 'Quotes received', 'desc': 'Received worker bids'},
      {'status': 'QUOTE_ACCEPTED', 'label': 'Worker assigned', 'desc': 'Worker assigned and details shared'},
      {'status': 'WORKER_EN_ROUTE', 'label': 'Worker en route', 'desc': 'Worker on the way'},
      {'status': 'WORKER_ARRIVED', 'label': 'Worker arrived', 'desc': 'Worker arrived at location'},
      {'status': 'JOB_STARTED', 'label': 'Job started', 'desc': 'Work is in progress'},
      {'status': 'JOB_DONE', 'label': 'Job done', 'desc': 'Job marked done by worker'},
      {'status': 'PAYMENT_DONE', 'label': 'Completed', 'desc': 'Payment confirmed and completed'},
    ];

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status progress',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: c.textPrimary,
            ),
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
                          color: isCompleted ? c.positive : c.cardBg2,
                          border: Border.all(
                            color: isCompleted ? c.positive : c.border,
                          ),
                        ),
                        child: isCompleted
                            ? const Icon(Icons.check,
                                size: 12, color: Colors.white)
                            : null,
                      ),
                      if (!isLast)
                        Container(
                          width: 2,
                          height: 38,
                          color: isCompleted ? c.positive : c.border,
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step['label']!,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isCompleted ? c.textPrimary : c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step['desc']!,
                          style: TextStyle(
                            fontSize: 12,
                            color: isCompleted ? c.textSecondary : c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (time.isNotEmpty)
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textMuted,
                        fontFeatures: AppTheme.tabularFigures,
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
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment confirmation',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: c.textPrimary,
            ),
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
              const SizedBox(width: 8),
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
    return Row(
      children: [
        Icon(
          confirmed ? LucideIcons.checkCircle2 : LucideIcons.circle,
          color: confirmed ? c.positive : c.textMuted,
          size: 18,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
        ),
      ],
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
          SevaButton(
            label: 'Start journey (en route)',
            icon: LucideIcons.navigation,
            onPressed: () => _updateTimelineStatus(
              'WORKER_EN_ROUTE',
              'Worker started journey',
            ),
          ),
        if (_isEnRoute)
          SevaButton(
            label: 'I have arrived (manual fallback)',
            icon: LucideIcons.mapPin,
            onPressed: () {
              _stopLocationTracking();
              _updateTimelineStatus(
                'WORKER_ARRIVED',
                'Worker arrived at location (Manual Arrive)',
              );
            },
          ),
        if (hasArrived && !isStarted)
          SevaButton(
            label: 'Start job',
            icon: LucideIcons.play,
            onPressed: () => _updateTimelineStatus(
              'JOB_STARTED',
              'Worker started the job',
            ),
          ),
        if (isStarted && !isDone)
          ElevatedButton.icon(
            onPressed: () => _updateTimelineStatus(
              'JOB_DONE',
              'Worker finished the job',
            ),
            icon: const Icon(LucideIcons.check, color: Colors.white, size: 18),
            label: const Text(
              'Finish job',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.positive,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              ),
            ),
          ),
        if (isDone && _jobDetails!['workerPaymentConfirmed'] != true)
          ElevatedButton.icon(
            onPressed: _confirmPayment,
            icon: const Icon(LucideIcons.check, color: Colors.white, size: 18),
            label: const Text(
              'Confirm payment received',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.positive,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (!hasArrived)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _cancelJob,
                  icon: Icon(LucideIcons.xCircle, color: c.danger, size: 18),
                  label: Text(
                    'Cancel job',
                    style: TextStyle(
                      color: c.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.danger, width: 1),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                  ),
                ),
              ),
            if (hasArrived)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showComplaintDialog,
                  icon: Icon(LucideIcons.alertTriangle,
                      color: c.warning, size: 18),
                  label: Text(
                    'File complaint',
                    style: TextStyle(
                      color: c.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.warning, width: 1),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

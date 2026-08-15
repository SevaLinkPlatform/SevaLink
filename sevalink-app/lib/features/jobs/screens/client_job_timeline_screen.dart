import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/themes/app_theme.dart';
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
  String? _error;
  Map<String, dynamic>? _jobDetails;
  List<dynamic> _timeline = [];
  Map<String, dynamic>? _assignedWorker;
  bool _hasReviewed = false;

  Timer? _pollingTimer;
  GoogleMapController? _mapController;

  List<LatLng> _routePoints = [];
  bool _isFetchingRoute = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _startPolling();
  }

  @override
  void dispose() {
    _stopPolling();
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
      final newJobDetails = jobResponse.data;

      final timelineResponse =
          await dio.get('/jobs/detail/${widget.jobId}/timeline');
      final newTimeline = timelineResponse.data;

      final status = newJobDetails?['status'] ?? 'OPEN';
      Map<String, dynamic>? newAssignedWorker;

      if (status != 'OPEN' && status != 'CANCELLED') {
        try {
          final workerResponse =
              await dio.get('/jobs/${widget.jobId}/assigned-worker');
          newAssignedWorker = workerResponse.data;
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

  Future<void> _confirmPayment() async {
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
        appBar: SevaAppBar(
          title: 'Job timeline',
          showBack: true,
          onBack: () {
            ref.invalidate(clientJobsProvider);
            context.go('/client/jobs');
          },
        ),
        body: Center(child: CircularProgressIndicator(color: c.accent)),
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

    final jobTitle = _jobDetails?['title'] ?? 'Job timeline';
    final jobStatus = _jobDetails?['status'] ?? 'ASSIGNED';
    final clientConfirmed = _jobDetails?['clientPaymentConfirmed'] ?? false;
    final workerConfirmed = _jobDetails?['workerPaymentConfirmed'] ?? false;

    final hasArrived = _isStepCompleted('WORKER_ARRIVED');
    final isDone = _isStepCompleted('JOB_DONE');
    final isEnRoute = _isStepCompleted('WORKER_EN_ROUTE') && !hasArrived;

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: jobTitle,
        showBack: true,
        onBack: () {
          ref.invalidate(clientJobsProvider);
          context.go('/client/jobs');
        },
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isEnRoute &&
                _assignedWorker?['latitude'] != null &&
                _assignedWorker?['longitude'] != null &&
                _jobDetails?['latitude'] != null &&
                _jobDetails?['longitude'] != null) ...[
              _buildLiveMapSection(c),
              const SizedBox(height: 16),
            ],
            if (_assignedWorker != null) ...[
              _buildWorkerCard(c),
              const SizedBox(height: 16),
            ],
            _buildStepperCard(c),
            const SizedBox(height: 16),
            if (isDone) ...[
              _buildPaymentStatusCard(c, clientConfirmed, workerConfirmed),
              const SizedBox(height: 16),
            ],
            _buildActions(c, jobStatus, hasArrived, isDone),
            const SizedBox(height: 36),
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
    final workerLatLng = LatLng(
      (_assignedWorker!['latitude'] as num).toDouble(),
      (_assignedWorker!['longitude'] as num).toDouble(),
    );

    return Container(
      height: 240,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: c.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: GoogleMap(
          initialCameraPosition: CameraPosition(target: jobLatLng, zoom: 13),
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
      ),
    );
  }

  Widget _buildWorkerCard(SevaLinkColors c) {
    final user = _assignedWorker!['user'] ?? {};
    final name = user['fullName'] ?? 'Worker';
    final phone = user['phoneNumber'] ?? '';
    final rating = (_assignedWorker!['rating'] ?? 5.0).toDouble();

    return SevaCard(
      child: Row(
        children: [
          SevaAvatar(name: name, radius: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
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
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    phone,
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ],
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
              icon: Icon(LucideIcons.messageSquare, color: c.accent, size: 18),
              onPressed: () {
                final userId = user['id'] ?? 0;
                if (userId != 0) {
                  context.push(
                    '/client/chat/$userId',
                    extra: {
                      'name': name,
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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status progress',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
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
                          height: 40,
                          color: isCompleted ? c.positive : c.border,
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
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
                            color:
                                isCompleted ? c.textSecondary : c.textMuted,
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
              const SizedBox(width: 12),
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
          confirmed ? LucideIcons.checkCircle2 : Icons.radio_button_unchecked,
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
    bool hasArrived,
    bool isDone,
  ) {
    final isCancelled = status == 'CANCELLED';
    final isCompleted = status == 'COMPLETED';

    if (isCancelled) return const SizedBox.shrink();

    if (isCompleted) {
      final workerId = _assignedWorker?['id'] as int?;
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
              Text(
                'Review submitted',
                style: TextStyle(
                  color: c.positive,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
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
        if (isDone && _jobDetails!['clientPaymentConfirmed'] != true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ElevatedButton.icon(
              onPressed: _confirmPayment,
              icon: const Icon(LucideIcons.check, color: Colors.white),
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
          ),
        Row(
          children: [
            if (!hasArrived)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _cancelJob,
                  icon: Icon(LucideIcons.x, color: c.danger, size: 18),
                  label: Text(
                    'Cancel job',
                    style: TextStyle(
                      color: c.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.danger, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                    ),
                  ),
                ),
              ),
            if (hasArrived)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showComplaintDialog,
                  icon: Icon(
                    LucideIcons.alertTriangle,
                    color: c.warning,
                    size: 18,
                  ),
                  label: Text(
                    'File complaint',
                    style: TextStyle(
                      color: c.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.warning, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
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

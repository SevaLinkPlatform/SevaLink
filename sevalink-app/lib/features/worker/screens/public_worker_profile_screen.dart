import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class PublicWorkerProfileScreen extends ConsumerStatefulWidget {
  final int workerId;
  final Map<String, dynamic>? initialWorker;
  final List<dynamic>? initialReviews;

  const PublicWorkerProfileScreen({
    super.key,
    required this.workerId,
    this.initialWorker,
    this.initialReviews,
  });

  @override
  ConsumerState<PublicWorkerProfileScreen> createState() =>
      _PublicWorkerProfileScreenState();
}

class _PublicWorkerProfileScreenState
    extends ConsumerState<PublicWorkerProfileScreen> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _worker;
  List<dynamic> _reviews = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialWorker != null) {
      _worker = widget.initialWorker;
      _reviews = widget.initialReviews ?? const [];
      _isLoading = false;
    } else {
      _fetchWorker();
    }
  }

  Future<void> _fetchWorker() async {
    try {
      final dio = ref.read(dioClientProvider).dio;
      final results = await Future.wait([
        dio.get('/workers/${widget.workerId}'),
        dio.get('/reviews/worker/${widget.workerId}'),
      ]);
      if (mounted) {
        setState(() {
          _worker = results[0].data as Map<String, dynamic>?;
          _reviews = results[1].data is List ? results[1].data as List : [];
          _isLoading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _callWorker(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: const SevaAppBar(title: 'Specialist profile', showBack: true),
        body: Center(child: CircularProgressIndicator(color: c.accent)),
      );
    }

    if (_error != null || _worker == null) {
      return Scaffold(
        backgroundColor: c.bodyBg,
        appBar: const SevaAppBar(title: 'Specialist profile', showBack: true),
        body: SevaEmptyState(
          icon: LucideIcons.alertCircle,
          title: 'Could not load profile',
          message: 'Please check your connection and try again',
          actionLabel: 'Retry',
          onAction: () {
            setState(() {
              _isLoading = true;
              _error = null;
            });
            _fetchWorker();
          },
        ),
      );
    }

    final user = _worker!['user'] as Map<String, dynamic>? ?? {};
    final workerUserId = (user['id'] as num?)?.toInt();
    final name = (user['fullName'] ?? 'Specialist').toString();
    final firstName = name.trim().isEmpty
        ? 'Specialist'
        : name.trim().split(RegExp(r'\s+')).first;
    final phone = (user['phoneNumber'] ?? '').toString();
    final location = (user['location'] ?? '').toString();
    final email = (user['email'] ?? '').toString();
    final avatarUrl = user['profileImageUrl'] as String?;

    final rating = (_worker!['rating'] as num?)?.toDouble() ?? 0.0;
    final totalJobs = (_worker!['totalJobs'] as num?)?.toInt() ?? 0;
    final bio = (_worker!['bio'] ?? '').toString();
    final experienceYears = () {
      final rawExp = _worker!['experienceYears'] as num?;
      if (rawExp != null && rawExp.toInt() > 0) {
        return rawExp.toInt();
      }
      final regex = RegExp(r'(\d+)\+?\s*(?:year|yr)', caseSensitive: false);
      final match = regex.firstMatch(bio);
      if (match != null) {
        return int.tryParse(match.group(1) ?? '1') ?? 1;
      }
      return 1;
    }();
    final skills = (_worker!['skills'] ?? '').toString();
    final hourlyRateNum = (_worker!['hourlyRate'] as num?) ?? 0;
    final rateType = (_worker!['rateType'] as String?)?.trim();
    final categoryName = (_worker!['category'] is Map)
        ? (_worker!['category']['name'] ?? '').toString()
        : '';

    final workerLat = (_worker!['latitude'] as num?)?.toDouble();
    final workerLng = (_worker!['longitude'] as num?)?.toDouble();
    double? clientLat;
    double? clientLng;
    try {
      final extra = ref.watch(authProvider.select((s) => s.profileExtra));
      clientLat = extra.latitude;
      clientLng = extra.longitude;
    } catch (_) {}
    final distanceLabel = DistanceHelper.formatDistanceKm(
      clientLat,
      clientLng,
      workerLat,
      workerLng,
    );

    final reviewCountDisplay =
        _reviews.isNotEmpty ? _reviews.length : totalJobs;

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SevaCanopyHeader(
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              greeting: name,
              subtitle: categoryName.isNotEmpty
                  ? categoryName
                  : 'Verified specialist',
              locationLabel: location.isNotEmpty
                  ? (distanceLabel != null
                      ? '$location · $distanceLabel'
                      : location)
                  : distanceLabel,
              trailingAction: SevaAvatar(
                imageUrl: avatarUrl,
                name: name,
                radius: 26,
                verified: true,
              ),
              overlappingBottom: _buildStatsBar(
                c,
                experienceYears: experienceYears,
                totalJobs: totalJobs,
                hourlyRateNum: hourlyRateNum,
                rateType: rateType,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  SevaCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.star,
                                  color: c.warning,
                                  size: 15,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  rating.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '($reviewCountDisplay ${reviewCountDisplay == 1 ? 'review' : 'reviews'})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SevaStatusBadge(
                              label: 'Verified',
                              tone: SevaStatusTone.positive,
                              icon: LucideIcons.shieldCheck,
                            ),
                            if (distanceLabel != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: c.insetWell,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  distanceLabel,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (phone.isNotEmpty ||
                            (workerUserId != null && workerUserId > 0)) ...[
                          const SizedBox(height: 12),
                          Divider(height: 1, color: c.divider),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              if (phone.isNotEmpty)
                                Expanded(
                                  child: SevaButton(
                                    label: 'Call',
                                    icon: LucideIcons.phone,
                                    variant: SevaButtonVariant.secondary,
                                    height: 42,
                                    onPressed: () => _callWorker(phone),
                                  ),
                                ),
                              if (phone.isNotEmpty &&
                                  workerUserId != null &&
                                  workerUserId > 0)
                                const SizedBox(width: 10),
                              if (workerUserId != null && workerUserId > 0)
                                Expanded(
                                  child: SevaButton(
                                    label: 'Message',
                                    icon: LucideIcons.messageSquare,
                                    variant: SevaButtonVariant.secondary,
                                    height: 42,
                                    onPressed: () => context.push(
                                      '/client/chat/$workerUserId',
                                      extra: {'name': name},
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (skills.isNotEmpty) ...[
                    _buildSection(
                      c,
                      'Skills',
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: skills
                            .split(',')
                            .map((s) => s.trim())
                            .where((s) => s.isNotEmpty)
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: c.cardBg2,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: c.border),
                                ),
                                child: Text(
                                  s,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (bio.isNotEmpty) ...[
                    _buildSection(
                      c,
                      'About',
                      Text(
                        bio,
                        style: TextStyle(
                          fontSize: 14,
                          color: c.textSecondary,
                          height: 1.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (email.isNotEmpty || phone.isNotEmpty) ...[
                    _buildSection(
                      c,
                      'Contact',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (phone.isNotEmpty)
                            Row(
                              children: [
                                Icon(LucideIcons.phone, color: c.accent, size: 16),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    phone,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textSecondary,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          if (phone.isNotEmpty && email.isNotEmpty)
                            const SizedBox(height: 10),
                          if (email.isNotEmpty)
                            Row(
                              children: [
                                Icon(LucideIcons.mail, color: c.accent, size: 16),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    email,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_reviews.isNotEmpty) ...[
                    _buildRatingSummaryCard(c),
                    const SizedBox(height: 14),
                  ],
                  _buildReviewsSection(c),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: c.cardBg,
            border: Border(top: BorderSide(color: c.border, width: 1)),
          ),
          child: SevaButton(
            label: 'Request quote from $firstName',
            icon: LucideIcons.filePlus,
            onPressed: () {
              context.push(
                '/client/jobs/post',
                extra: {
                  'category': categoryName,
                  'invitedWorkerId': widget.workerId,
                  'invitedWorkerName': name,
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatsBar(
    SevaLinkColors c, {
    required int experienceYears,
    required int totalJobs,
    required num hourlyRateNum,
    required String? rateType,
  }) {
    final rateValue = hourlyRateNum > 0
        ? SevaCurrency.formatLkr(hourlyRateNum)
        : 'Quote';
    final rateLabel = hourlyRateNum > 0
        ? SevaCurrency.formatRateUnit(rateType)
        : 'on request';

    return SevaCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _buildStatColumn(
              c,
              icon: LucideIcons.briefcase,
              value: '$experienceYears yrs',
              label: 'Experience',
            ),
            VerticalDivider(width: 12, thickness: 1, color: c.divider),
            _buildStatColumn(
              c,
              icon: LucideIcons.checkCircle2,
              value: '$totalJobs',
              label: 'Jobs done',
            ),
            VerticalDivider(width: 12, thickness: 1, color: c.divider),
            _buildStatColumn(
              c,
              icon: LucideIcons.wallet,
              value: rateValue,
              label: rateLabel,
              highlight: hourlyRateNum > 0,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(
    SevaLinkColors c, {
    required IconData icon,
    required String value,
    required String label,
    bool highlight = false,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: c.accent, size: 17),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
              color: highlight ? c.accent : c.textPrimary,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: c.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(SevaLinkColors c, String title, Widget child) {
    return SizedBox(
      width: double.infinity,
      child: SevaCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildRatingSummaryCard(SevaLinkColors c) {
    final counts = [0, 0, 0, 0, 0];
    double total = 0;
    for (final review in _reviews) {
      final r = (review['rating'] as num?)?.toInt() ?? 0;
      if (r >= 1 && r <= 5) {
        counts[r - 1]++;
        total += r;
      }
    }
    final avg = _reviews.isEmpty ? 0.0 : total / _reviews.length;
    final maxCount = counts.reduce((a, b) => a > b ? a : b);

    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ratings and reviews',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                children: [
                  Text(
                    avg.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                      height: 1,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < avg.round()
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: c.warning,
                        size: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_reviews.length} ${_reviews.length == 1 ? 'review' : 'reviews'}',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: List.generate(5, (i) {
                    final starLabel = 5 - i;
                    final count = counts[starLabel - 1];
                    final fraction = maxCount == 0 ? 0.0 : count / maxCount;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text(
                            '$starLabel',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.star_rounded, color: c.warning, size: 13),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fraction,
                                backgroundColor: c.cardBg2,
                                valueColor: AlwaysStoppedAnimation(c.accent),
                                minHeight: 7,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 20,
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsSection(SevaLinkColors c) {
    if (_reviews.isEmpty) {
      return const SevaCard(
        padding: EdgeInsets.all(16),
        child: SevaEmptyState(
          icon: LucideIcons.messageSquare,
          title: 'No reviews yet',
          message: 'No reviews have been posted yet',
        ),
      );
    }

    return Column(
      children: _reviews.map((review) => _buildReviewCard(c, review)).toList(),
    );
  }

  Widget _buildReviewCard(SevaLinkColors c, dynamic review) {
    final client = review['client'] as Map? ?? {};
    final clientName = client['fullName'] as String? ?? 'Client';
    final rating = (review['rating'] as num?)?.toInt() ?? 0;
    final comment = review['comment'] as String? ?? '';
    final photoUrlsRaw = review['photoUrls'] as String? ?? '';
    final photoFileNames = photoUrlsRaw.isNotEmpty
        ? photoUrlsRaw.split(',').where((s) => s.trim().isNotEmpty).toList()
        : <String>[];
    final createdAt = review['createdAt'] as String?;
    final dateLabel = _formatRelativeDate(createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SevaCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SevaAvatar(name: clientName, radius: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clientName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          ...List.generate(
                            5,
                            (i) => Icon(
                              i < rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: c.warning,
                              size: 14,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              dateLabel,
                              style: TextStyle(fontSize: 11, color: c.textMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (comment.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                comment,
                style: TextStyle(
                  fontSize: 13,
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
            if (photoFileNames.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: photoFileNames.map((fileName) {
                    final url = ApiEndpoints.rewriteImageUrl(
                      '${ApiEndpoints.baseUrl.replaceAll('/api', '')}/api/public/uploads/$fileName',
                    );
                    return Container(
                      margin: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusControl),
                        child: Image.network(
                          url,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 72,
                            height: 72,
                            color: c.cardBg2,
                            child: Icon(
                              LucideIcons.imageOff,
                              color: c.textMuted,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatRelativeDate(String? isoDate) {
    if (isoDate == null) return '';
    try {
      final dt = DateTime.parse(isoDate);
      final diff = DateTime.now().difference(dt);
      if (diff.inDays >= 365) return '${(diff.inDays / 365).floor()} yr ago';
      if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()} mo ago';
      if (diff.inDays >= 1) {
        return '${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
      }
      if (diff.inHours >= 1) return '${diff.inHours} hr ago';
      if (diff.inMinutes >= 1) return '${diff.inMinutes} min ago';
      return 'Just now';
    } catch (_) {
      return '';
    }
  }
}

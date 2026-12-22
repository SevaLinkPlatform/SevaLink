import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class ClientJobsScreen extends ConsumerStatefulWidget {
  const ClientJobsScreen({super.key, this.showBottomNav = true});

  final bool showBottomNav;

  @override
  ConsumerState<ClientJobsScreen> createState() => _ClientJobsScreenState();
}

class _ClientJobsScreenState extends ConsumerState<ClientJobsScreen>
    with WidgetsBindingObserver {
  final int _currentNavIndex = 1;
  int _selectedTabIndex = 0;
  final List<String> _statusFilters = const [
    'OPEN',
    'ASSIGNED',
    'COMPLETED',
    'CANCELLED',
  ];
  int _prevCompletedCount = 0;

  void _onNavTapped(int index) {
    if (index == _currentNavIndex) return;
    switch (index) {
      case 0:
        context.go('/client/home');
        break;
      case 1:
        break;
      case 2:
        context.go('/client/chat');
        break;
      case 3:
        context.go('/client/profile');
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshJobs();
    }
  }

  void _refreshJobs() {
    final user = ref.read(authProvider).user;
    if (user != null) {
      ref.invalidate(clientJobStatsProvider(user.id));
      ref.invalidate(clientJobsProvider);
    }
  }

  String _timeAgo(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      final diff = DateTime.now().difference(date);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${(diff.inDays / 7).floor()}w ago';
    } catch (_) {
      return '';
    }
  }

  Future<void> _deleteJob(int jobId) async {
    try {
      final repository = ref.read(clientJobsRepositoryProvider);
      await repository.deleteJob(jobId);
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Job post removed'),
          backgroundColor: c.positive,
        ),
      );
      _refreshJobs();
    } catch (e) {
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: c.danger,
        ),
      );
    }
  }

  void _showDeleteConfirmationDialog(int jobId) {
    final c = context.sevaColors;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.cardBg,
        title: Text(
          'Remove job post?',
          style: TextStyle(color: c.textPrimary),
        ),
        content: Text(
          'Are you sure you want to permanently remove this job post? This will remove all associated quotations and progress.',
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteJob(jobId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.danger,
              minimumSize: const Size(88, 40),
            ),
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String _formatBudgetRange(dynamic rawMin, dynamic rawMax) {
    final minVal = (rawMin as num?)?.toDouble();
    final maxVal = (rawMax as num?)?.toDouble();
    if ((minVal == null || minVal <= 0) && (maxVal == null || maxVal <= 0)) {
      return 'Budget flexible';
    }
    final low = minVal ?? maxVal ?? 0;
    final high = maxVal ?? minVal ?? 0;
    if (high <= low) {
      return SevaCurrency.formatLkr(low);
    }
    return '${SevaCurrency.formatLkr(low)} – ${SevaCurrency.formatLkr(high)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final user = ref.watch(authProvider).user;
    final clientId = user?.id ?? 0;
    final statsAsync = ref.watch(clientJobStatsProvider(clientId));
    final jobsAsync = ref.watch(
      clientJobsProvider(
        ClientJobsParams(
          clientId: clientId,
          status: _statusFilters[_selectedTabIndex],
        ),
      ),
    );

    final completedAsync = ref.watch(
      clientJobsProvider(
        ClientJobsParams(clientId: clientId, status: 'COMPLETED'),
      ),
    );
    completedAsync.whenData((completedJobs) {
      final count = completedJobs.length;
      if (count > _prevCompletedCount) {
        _prevCompletedCount = count;
        if (_selectedTabIndex != 2) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _selectedTabIndex = 2);
          });
        }
      } else {
        _prevCompletedCount = count;
      }
    });

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'My jobs',
        showBack: true,
        onBack: () => context.go('/client/home'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SevaTapScale(
              onTap: () => context.push('/client/jobs/post'),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.accent.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.plus, color: c.accent, size: 15),
                    const SizedBox(width: 4),
                    Text(
                      'Post',
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Stats Row
          Container(
            color: c.cardBg,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: statsAsync.when(
              data: (stats) => Row(
                children: [
                  Expanded(
                    child: _buildStatSquare(c, '${stats['total'] ?? 0}', 'Total'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatSquare(c, '${stats['open'] ?? 0}', 'Open'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child:
                        _buildStatSquare(c, '${stats['active'] ?? 0}', 'Active'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatSquare(c, '${stats['done'] ?? 0}', 'Done'),
                  ),
                ],
              ),
              loading: () => Row(
                children: List.generate(
                  4,
                  (i) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i == 3 ? 0 : 8),
                      child: const SevaSkeleton(
                        height: 60,
                        radius: AppTheme.radiusControl,
                      ),
                    ),
                  ),
                ),
              ),
              error: (_, _) => Row(
                children: [
                  Expanded(child: _buildStatSquare(c, '0', 'Total')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatSquare(c, '0', 'Open')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatSquare(c, '0', 'Active')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatSquare(c, '0', 'Done')),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: c.border),

          // Stadium Filter Tabs
          Container(
            color: c.cardBg,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStadiumTab(c, 0, 'Open', LucideIcons.sparkles),
                  const SizedBox(width: 8),
                  _buildStadiumTab(c, 1, 'In progress', LucideIcons.clock),
                  const SizedBox(width: 8),
                  _buildStadiumTab(c, 2, 'Completed', LucideIcons.checkCircle2),
                  const SizedBox(width: 8),
                  _buildStadiumTab(c, 3, 'Cancelled', LucideIcons.xCircle),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: c.border),

          // Count Row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: jobsAsync.when(
                    data: (jobs) => Text(
                      '${jobs.length} job${jobs.length == 1 ? '' : 's'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    loading: () => Text(
                      'Loading...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: c.textMuted),
                    ),
                    error: (_, _) => Text(
                      '0 jobs',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: c.textMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SevaTapScale(
                  onTap: _refreshJobs,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.refreshCw, size: 13, color: c.accent),
                      const SizedBox(width: 5),
                      Text(
                        'Refresh',
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Job List
          Expanded(
            child: AnimatedSwitcher(
              duration: SevaMotion.medium,
              switchInCurve: SevaMotion.easeOut,
              switchOutCurve: SevaMotion.easeOut,
              child: KeyedSubtree(
                key: ValueKey(_selectedTabIndex),
                child: jobsAsync.when(
                  data: (jobs) => jobs.isEmpty
                      ? _buildEmptyState(c)
                      : RefreshIndicator(
                          color: c.accent,
                          onRefresh: () async => _refreshJobs(),
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: jobs.length,
                            itemBuilder: (context, index) =>
                                _buildJobCard(c, jobs[index]),
                          ),
                        ),
                  loading: () => ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: 3,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, _) => const SevaCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SevaSkeleton(width: 180, height: 16),
                          SizedBox(height: 8),
                          SevaSkeleton(width: 90, height: 12),
                          SizedBox(height: 14),
                          SevaSkeleton(height: 12),
                        ],
                      ),
                    ),
                  ),
                  error: (e, _) => SevaEmptyState(
                    icon: LucideIcons.alertTriangle,
                    title: 'Error loading jobs',
                    message: e.toString(),
                    actionLabel: 'Retry',
                    onAction: _refreshJobs,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.showBottomNav
          ? SevaBottomNavBar.client(
              currentIndex: _currentNavIndex,
              onTap: _onNavTapped,
            )
          : null,
    );
  }

  Widget _buildEmptyState(SevaLinkColors c) {
    final isOpenTab = _selectedTabIndex == 0;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SevaIllustration.emptyRequests(height: 118),
            const SizedBox(height: 14),
            Text(
              isOpenTab ? 'No open jobs yet' : 'No jobs in this tab',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isOpenTab
                  ? 'Post a job to receive quotes from verified specialists nearby.'
                  : 'Jobs matching this stage will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (isOpenTab) ...[
              const SizedBox(height: 16),
              SevaButton(
                label: 'Post a job',
                icon: LucideIcons.plus,
                fullWidth: false,
                height: 44,
                onPressed: () => context.push('/client/jobs/post'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatSquare(SevaLinkColors c, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStadiumTab(
    SevaLinkColors c,
    int index,
    String title,
    IconData icon,
  ) {
    final isSelected = _selectedTabIndex == index;
    return SevaTapScale(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : c.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : c.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobCard(SevaLinkColors c, Map<String, dynamic> job) {
    final status = (job['status'] ?? 'OPEN').toString();
    final urgency = (job['urgency'] ?? 'FLEXIBLE').toString().toUpperCase();
    final categoryName = (job['categoryName'] ?? 'General').toString();
    final quoteCount = (job['quoteCount'] as num?)?.toInt() ?? 0;
    final lowestQuotePrice = (job['lowestQuotePrice'] as num?)?.toDouble();
    final agreedPrice = (job['agreedPrice'] as num?)?.toDouble();
    final assignedWorkerName = job['assignedWorkerName']?.toString();
    final assignedWorkerAvatar = job['assignedWorkerAvatar']?.toString();
    final quoteWorkerNames = (job['quoteWorkerNames'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final quoteWorkerAvatars = (job['quoteWorkerAvatars'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final createdAt = job['createdAt']?.toString();
    final timeAgoText = _timeAgo(createdAt);
    final budgetText = _formatBudgetRange(job['budgetMin'], job['budgetMax']);
    final trade = SevaTradeCatalog.match(categoryName);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SevaCard(
        padding: const EdgeInsets.all(16),
        onTap: () {
          if (job['id'] != null) {
            if (status == 'OPEN') {
              context.push('/client/jobs/${job['id']}/quotes', extra: job);
            } else {
              context.push('/client/jobs/${job['id']}/timeline');
            }
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: c.cardBg2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: SvgPicture.asset(trade.svgAsset),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (job['title'] ?? 'Untitled job').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            categoryName,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (timeAgoText.isNotEmpty)
                            Text(
                              '• $timeAgoText',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                SevaStatusBadge.fromStatus(status),
                PopupMenuButton<String>(
                  icon: Icon(
                    LucideIcons.moreVertical,
                    color: c.textMuted,
                    size: 18,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onSelected: (value) {
                    if (value == 'delete' && job['id'] != null) {
                      _showDeleteConfirmationDialog(
                        (job['id'] as num).toInt(),
                      );
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(LucideIcons.trash2, color: c.danger, size: 16),
                          const SizedBox(width: 8),
                          Text('Remove job', style: TextStyle(color: c.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if ((job['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                job['description'].toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: c.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.cardBg2,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.wallet, size: 13, color: c.accent),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          budgetText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (urgency == 'URGENT')
                  const SevaStatusBadge(
                    label: 'Urgent',
                    tone: SevaStatusTone.danger,
                    icon: LucideIcons.zap,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (status == 'OPEN')
              _buildQuotePreviewStrip(
                c: c,
                job: job,
                quoteCount: quoteCount,
                lowestQuotePrice: lowestQuotePrice,
                workerNames: quoteWorkerNames,
                workerAvatars: quoteWorkerAvatars,
              )
            else if (assignedWorkerName != null &&
                assignedWorkerName.trim().isNotEmpty)
              _buildAssignedWorkerStrip(
                c: c,
                workerName: assignedWorkerName,
                workerAvatar: assignedWorkerAvatar,
                agreedPrice: agreedPrice,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuotePreviewStrip({
    required SevaLinkColors c,
    required Map<String, dynamic> job,
    required int quoteCount,
    required double? lowestQuotePrice,
    required List<String> workerNames,
    required List<String> workerAvatars,
  }) {
    final avatarCount = quoteCount.clamp(0, 3);
    final hasQuotes = quoteCount > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: hasQuotes ? c.accentSoft : c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(
          color: hasQuotes ? c.accent.withValues(alpha: 0.28) : c.border,
        ),
      ),
      child: Row(
        children: [
          if (hasQuotes && avatarCount > 0) ...[
            SizedBox(
              width: 24.0 + (avatarCount - 1) * 14.0,
              height: 24,
              child: Stack(
                children: List.generate(avatarCount, (i) {
                  final avatarUrl =
                      i < workerAvatars.length ? workerAvatars[i] : '';
                  final name = i < workerNames.length ? workerNames[i] : 'S';
                  return Positioned(
                    left: i * 14.0,
                    child: SevaAvatar(
                      imageUrl: avatarUrl,
                      name: name,
                      radius: 12,
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 10),
          ] else ...[
            Icon(
              hasQuotes ? LucideIcons.fileText : LucideIcons.clock,
              size: 15,
              color: hasQuotes ? c.accent : c.textMuted,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasQuotes
                      ? '$quoteCount quote${quoteCount == 1 ? '' : 's'} received'
                      : 'Waiting for quotes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hasQuotes ? c.textPrimary : c.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                if (hasQuotes &&
                    lowestQuotePrice != null &&
                    lowestQuotePrice > 0)
                  Text(
                    'From ${SevaCurrency.formatLkr(lowestQuotePrice)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hasQuotes ? 'Review' : 'View',
                style: TextStyle(
                  color: hasQuotes ? c.accent : c.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                LucideIcons.chevronRight,
                size: 15,
                color: hasQuotes ? c.accent : c.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedWorkerStrip({
    required SevaLinkColors c,
    required String workerName,
    String? workerAvatar,
    double? agreedPrice,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          SevaAvatar(
            imageUrl: workerAvatar,
            name: workerName,
            radius: 14,
            verified: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (agreedPrice != null && agreedPrice > 0)
                  Text(
                    SevaCurrency.formatLkr(agreedPrice),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Track',
                style: TextStyle(
                  color: c.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              Icon(LucideIcons.chevronRight, size: 15, color: c.accent),
            ],
          ),
        ],
      ),
    );
  }
}

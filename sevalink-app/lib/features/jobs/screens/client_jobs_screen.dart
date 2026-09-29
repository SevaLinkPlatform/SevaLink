import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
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
  final List<String> _statusFilters = [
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
          content: const Text('Job post deleted'),
          backgroundColor: c.positive,
        ),
      );
      final user = ref.read(authProvider).user;
      if (user != null) {
        ref.invalidate(clientJobStatsProvider(user.id));
        ref.invalidate(clientJobsProvider);
      }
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
          'Are you sure you want to permanently remove this job post? This will delete all associated quotations and progress.',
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
            child: IconButton(
              onPressed: () => context.push('/client/jobs/post'),
              tooltip: 'Post a job',
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                ),
                child: Icon(LucideIcons.plus, color: c.accent, size: 18),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                    child: _buildStatSquare(
                      c,
                      '${stats['active'] ?? 0}',
                      'Active',
                    ),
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
                        height: 64,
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

          // Status Filter Tabs
          Container(
            color: c.cardBg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildTabItem(c, 0, 'Open', null),
                  const SizedBox(width: 8),
                  _buildTabItem(c, 1, 'In progress', null),
                  const SizedBox(width: 8),
                  _buildTabItem(c, 2, 'Completed', LucideIcons.checkCircle2),
                  const SizedBox(width: 8),
                  _buildTabItem(c, 3, 'Cancelled', LucideIcons.x),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: c.border),

          // Count Row
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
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
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    loading: () => Text(
                      'Loading...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: c.textMuted),
                    ),
                    error: (_, _) => Text(
                      '0 jobs',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: c.textMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SevaTapScale(
                  onTap: _refreshJobs,
                  child: Text(
                    'Refresh',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Job List with AnimatedSwitcher on tab changes
          Expanded(
            child: AnimatedSwitcher(
              duration: SevaMotion.medium,
              switchInCurve: SevaMotion.easeOut,
              switchOutCurve: SevaMotion.easeOut,
              child: KeyedSubtree(
                key: ValueKey(_selectedTabIndex),
                child: jobsAsync.when(
                  data: (jobs) => jobs.isEmpty
                      ? SevaEmptyState(
                          icon: LucideIcons.briefcase,
                          title: 'No jobs found',
                          message: _selectedTabIndex == 0
                              ? 'Post a job to start receiving quotes from workers.'
                              : 'Jobs in this category will appear here.',
                          actionLabel:
                              _selectedTabIndex == 0 ? 'Post a job' : null,
                          onAction: _selectedTabIndex == 0
                              ? () => context.push('/client/jobs/post')
                              : null,
                        )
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

  Widget _buildStatSquare(SevaLinkColors c, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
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
              fontSize: 18,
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
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(
    SevaLinkColors c,
    int index,
    String title,
    IconData? icon,
  ) {
    final isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? c.accentSoft : c.cardBg2,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          border: Border.all(
            color: isSelected ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: isSelected ? c.accent : c.textMuted,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              title,
              style: TextStyle(
                color: isSelected ? c.accent : c.textSecondary,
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
    final urgency = (job['urgency'] ?? 'FLEXIBLE').toString();
    final budgetMin = job['budgetMin'];
    final budgetMax = job['budgetMax'];
    final quoteCount = (job['quoteCount'] as num?)?.toInt() ?? 0;
    final createdAt = job['createdAt']?.toString();
    final timeAgoText = _timeAgo(createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SevaCard(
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
                Expanded(
                  child: Text(
                    job['title'] ?? 'Untitled job',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
                      _showDeleteConfirmationDialog(job['id']);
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
            const SizedBox(height: 4),
            Text(
              job['categoryName'] ?? 'General',
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                fontWeight: FontWeight.w500,
              ),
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
                  height: 1.45,
                ),
              ),
            ],
            if (urgency == 'URGENT') ...[
              const SizedBox(height: 10),
              const SevaStatusBadge(
                label: 'Urgent',
                tone: SevaStatusTone.danger,
              ),
            ],
            const SizedBox(height: 14),
            Divider(color: c.divider, height: 1),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    (budgetMin != null || budgetMax != null)
                        ? 'Rs. ${_formatBudget(budgetMin ?? 0)} - Rs. ${_formatBudget(budgetMax ?? budgetMin ?? 0)}'
                        : 'Budget flexible',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (timeAgoText.isNotEmpty) ...[
                        Flexible(
                          child: Text(
                            timeAgoText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: GestureDetector(
                          onTap: () {
                            if (job['id'] != null) {
                              context.push(
                                '/client/jobs/${job['id']}/quotes',
                                extra: job,
                              );
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusTag),
                            ),
                            child: Text(
                              '$quoteCount quote${quoteCount == 1 ? '' : 's'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatBudget(dynamic amount) {
    if (amount == null) return '0';
    final numVal = amount is double ? amount.toInt() : (amount as num).toInt();
    if (numVal >= 1000) {
      return '${(numVal / 1000).toStringAsFixed(numVal % 1000 == 0 ? 0 : 1)}K'
          .replaceAll('.0K', ',000');
    }
    return numVal.toString();
  }
}

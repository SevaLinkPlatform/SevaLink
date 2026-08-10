import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class MyJobsScreen extends ConsumerStatefulWidget {
  final bool showBackButton;
  const MyJobsScreen({super.key, this.showBackButton = false});

  @override
  ConsumerState<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends ConsumerState<MyJobsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  int _tabIndex = 0;
  int _prevCompletedCount = -1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (_tabController.index != _tabIndex) {
      setState(() => _tabIndex = _tabController.index);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(workerJobsListProvider.notifier).loadJobs();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  List<WorkerJob> _byStatus(List<WorkerJob> all, JobStatus s) =>
      all.where((j) => j.status == s).toList();

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final jobsState = ref.watch(workerJobsListProvider);
    final jobs = jobsState.jobs;
    final isLoading = jobsState.isLoading;
    final error = jobsState.error;

    final active = _byStatus(jobs, JobStatus.active);
    final pending = _byStatus(jobs, JobStatus.pending);
    final completed = _byStatus(jobs, JobStatus.completed);

    if (!isLoading) {
      if (_prevCompletedCount >= 0 && completed.length > _prevCompletedCount) {
        _prevCompletedCount = completed.length;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _tabController.index != 2) {
            _tabController.animateTo(2);
            setState(() => _tabIndex = 2);
          }
        });
      } else {
        _prevCompletedCount = completed.length;
      }
    }

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'My jobs',
        showBack: widget.showBackButton,
      ),
      body: Column(
        children: [
          _buildHeader(c, active.length, pending.length, completed.length),
          Expanded(
            child: isLoading
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: List.generate(
                        3,
                        (_) => const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: SevaSkeleton(
                            height: 128,
                            radius: AppTheme.radiusCard,
                          ),
                        ),
                      ),
                    ),
                  )
                : error != null
                    ? SevaEmptyState(
                        icon: LucideIcons.alertCircle,
                        title: 'Failed to load jobs',
                        message: error.replaceAll('Exception: ', ''),
                        actionLabel: 'Try again',
                        onAction: () =>
                            ref.read(workerJobsListProvider.notifier).loadJobs(),
                      )
                    : AnimatedSwitcher(
                        duration: SevaMotion.medium,
                        switchInCurve: SevaMotion.easeOut,
                        switchOutCurve: SevaMotion.easeOut,
                        child: KeyedSubtree(
                          key: ValueKey(_tabIndex),
                          child: _buildTabContent(active, pending, completed),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(
    List<WorkerJob> active,
    List<WorkerJob> pending,
    List<WorkerJob> completed,
  ) {
    Future<void> onRefresh() =>
        ref.read(workerJobsListProvider.notifier).loadJobs();

    switch (_tabIndex) {
      case 0:
        return _JobList(
          jobs: active,
          emptyLabel: 'No in-progress jobs right now',
          onRefresh: onRefresh,
        );
      case 1:
        return _JobList(
          jobs: pending,
          emptyLabel: 'No pending quotes right now',
          onRefresh: onRefresh,
        );
      case 2:
      default:
        return _JobList(
          jobs: completed,
          emptyLabel: 'No completed jobs yet',
          onRefresh: onRefresh,
        );
    }
  }

  Widget _buildHeader(
    SevaLinkColors c,
    int active,
    int pending,
    int completed,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                _summaryChip(c, '$active', 'In progress', c.accent),
                const SizedBox(width: 10),
                _summaryChip(c, '$pending', 'Pending', c.warning),
                const SizedBox(width: 10),
                _summaryChip(c, '$completed', 'Completed', c.positive),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            onTap: (index) => setState(() => _tabIndex = index),
            indicatorColor: c.accent,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelColor: c.accent,
            unselectedLabelColor: c.textMuted,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
            tabs: [
              Tab(text: 'In progress ($active)'),
              Tab(text: 'Pending ($pending)'),
              Tab(text: 'Completed ($completed)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryChip(
    SevaLinkColors c,
    String count,
    String label,
    Color toneColor,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: c.cardBg2,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                color: toneColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(color: c.textSecondary, fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _JobList extends StatelessWidget {
  final List<WorkerJob> jobs;
  final String emptyLabel;
  final RefreshCallback? onRefresh;

  const _JobList({
    required this.jobs,
    required this.emptyLabel,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    final Widget content;
    if (jobs.isEmpty) {
      content = LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: SevaEmptyState(
              icon: LucideIcons.briefcase,
              title: emptyLabel,
              message: 'Pull down to refresh',
            ),
          ),
        ),
      );
    } else {
      content = ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: jobs.length,
        itemBuilder: (context, i) => _JobCard(job: jobs[i]),
      );
    }

    if (onRefresh != null) {
      return RefreshIndicator(
        onRefresh: onRefresh!,
        color: c.accent,
        child: content,
      );
    }
    return content;
  }
}

class _JobCard extends StatelessWidget {
  final WorkerJob job;
  const _JobCard({required this.job});

  String get _statusKey {
    switch (job.status) {
      case JobStatus.active:
        return 'IN_PROGRESS';
      case JobStatus.pending:
        return 'PENDING';
      case JobStatus.completed:
        return 'COMPLETED';
    }
  }

  IconData get _statusIcon {
    switch (job.status) {
      case JobStatus.active:
        return LucideIcons.playCircle;
      case JobStatus.pending:
        return LucideIcons.clock;
      case JobStatus.completed:
        return LucideIcons.checkCircle2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    final Color iconColor;
    final Color iconBg;
    switch (job.status) {
      case JobStatus.active:
        iconColor = c.accent;
        iconBg = c.accentSoft;
        break;
      case JobStatus.pending:
        iconColor = c.warning;
        iconBg = c.warningBg;
        break;
      case JobStatus.completed:
        iconColor = c.positive;
        iconBg = c.positiveBg;
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SevaCard(
        onTap: () => context.push('/worker/jobs/${job.id}/timeline'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  ),
                  child: Icon(_statusIcon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      if (job.category != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          job.category!,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SevaStatusBadge.fromStatus(_statusKey),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 12),
            _infoRow(LucideIcons.user, job.clientName, c),
            const SizedBox(height: 6),
            _infoRow(LucideIcons.mapPin, job.location, c),
            const SizedBox(height: 6),
            _infoRow(LucideIcons.calendar, job.date, c),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.cardBg2,
                    borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    job.budget,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
                const Spacer(),
                Icon(LucideIcons.chevronRight, size: 16, color: c.textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, SevaLinkColors c) {
    return Row(
      children: [
        Icon(icon, size: 14, color: c.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: c.textSecondary, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

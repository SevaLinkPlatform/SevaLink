import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class MyJobsScreen extends ConsumerStatefulWidget {
  final bool showBackButton;
  const MyJobsScreen({super.key, this.showBackButton = false});

  @override
  ConsumerState<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends ConsumerState<MyJobsScreen>
    with WidgetsBindingObserver {
  int _selectedFilterIndex = 0; // 0=In progress, 1=Pending, 2=Completed
  int _prevCompletedCount = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
          if (mounted && _selectedFilterIndex != 2) {
            setState(() => _selectedFilterIndex = 2);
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
                ? ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 3,
                    itemBuilder: (_, _) => const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: SevaSkeleton(
                        height: 138,
                        radius: AppTheme.radiusCard,
                      ),
                    ),
                  )
                : error != null
                    ? SevaEmptyState(
                        icon: LucideIcons.alertCircle,
                        title: 'Failed to load jobs',
                        message: error.replaceAll('Exception: ', ''),
                        actionLabel: 'Try again',
                        onAction: () => ref
                            .read(workerJobsListProvider.notifier)
                            .loadJobs(),
                      )
                    : AnimatedSwitcher(
                        duration: SevaMotion.medium,
                        switchInCurve: SevaMotion.easeOut,
                        switchOutCurve: SevaMotion.easeOut,
                        child: KeyedSubtree(
                          key: ValueKey(_selectedFilterIndex),
                          child: _buildFilteredList(
                            active,
                            pending,
                            completed,
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredList(
    List<WorkerJob> active,
    List<WorkerJob> pending,
    List<WorkerJob> completed,
  ) {
    Future<void> onRefresh() =>
        ref.read(workerJobsListProvider.notifier).loadJobs();

    switch (_selectedFilterIndex) {
      case 0:
        return _JobDocketList(
          jobs: active,
          emptyTitle: 'No active jobs right now',
          emptyMessage:
              'Accepted quotes and ongoing assignments appear here. Pull down to refresh.',
          onRefresh: onRefresh,
        );
      case 1:
        return _JobDocketList(
          jobs: pending,
          emptyTitle: 'No pending quotes',
          emptyMessage:
              'Quotes awaiting client approval will appear here. Pull down to refresh.',
          onRefresh: onRefresh,
        );
      case 2:
      default:
        return _JobDocketList(
          jobs: completed,
          emptyTitle: 'No completed jobs yet',
          emptyMessage:
              'Finished jobs with confirmed payment are archived here.',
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                _summaryChip(c, '$active', 'In progress', c.accent),
                const SizedBox(width: 8),
                _summaryChip(c, '$pending', 'Pending', c.warning),
                const SizedBox(width: 8),
                _summaryChip(c, '$completed', 'Completed', c.positive),
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStadiumFilter(
                    c,
                    index: 0,
                    label: 'In progress ($active)',
                    icon: LucideIcons.wrench,
                  ),
                  const SizedBox(width: 8),
                  _buildStadiumFilter(
                    c,
                    index: 1,
                    label: 'Pending ($pending)',
                    icon: LucideIcons.clock,
                  ),
                  const SizedBox(width: 8),
                  _buildStadiumFilter(
                    c,
                    index: 2,
                    label: 'Completed ($completed)',
                    icon: LucideIcons.checkCircle2,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStadiumFilter(
    SevaLinkColors c, {
    required int index,
    required String label,
    required IconData icon,
  }) {
    final selected = _selectedFilterIndex == index;
    return SevaTapScale(
      onTap: () => setState(() => _selectedFilterIndex = index),
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? c.accent : c.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: selected ? Colors.white : c.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? Colors.white : c.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ],
        ),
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: c.cardBg2,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            Text(
              count,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.monoTextStyle(
                color: toneColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobDocketList extends StatelessWidget {
  final List<WorkerJob> jobs;
  final String emptyTitle;
  final String emptyMessage;
  final RefreshCallback? onRefresh;

  const _JobDocketList({
    required this.jobs,
    required this.emptyTitle,
    required this.emptyMessage,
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
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 32
                  ? constraints.maxHeight - 32
                  : 0,
            ),
            child: Center(
              child: SevaCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SevaIllustration.emptyRequests(height: 132),
                    const SizedBox(height: 14),
                    Text(
                      emptyTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      emptyMessage,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      content = ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: jobs.length,
        itemBuilder: (context, i) => _DocketCard(job: jobs[i]),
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

class _DocketCard extends StatelessWidget {
  final WorkerJob job;
  const _DocketCard({required this.job});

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

  String _formatBudget(String raw) {
    final cleaned = raw.replaceAll('Rs.', '').replaceAll(',', '').trim();
    final numVal = num.tryParse(cleaned);
    if (numVal != null) {
      return SevaCurrency.formatLkr(numVal);
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final trade = SevaTradeCatalog.match(job.category ?? '');
    final approxArea = getApproximateLocation(job.location);
    final areaLabel = approxArea.isNotEmpty ? approxArea : job.location;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SevaCard(
        onTap: () => context.push('/worker/jobs/${job.id}/timeline'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: c.border),
                  ),
                  child: SvgPicture.asset(trade.svgAsset),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        job.category != null && job.category!.trim().isNotEmpty
                            ? job.category!
                            : trade.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SevaStatusBadge.fromStatus(_statusKey),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (job.clientName.trim().isNotEmpty)
                  _DocketToken(
                    icon: LucideIcons.user,
                    label: job.clientName.trim(),
                  ),
                if (areaLabel.trim().isNotEmpty)
                  _DocketToken(
                    icon: LucideIcons.mapPin,
                    label: areaLabel.trim(),
                  ),
                if (job.date.trim().isNotEmpty)
                  _DocketToken(
                    icon: LucideIcons.calendar,
                    label: job.date.trim(),
                    mono: true,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      _formatBudget(job.budget),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.monoTextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      job.status == JobStatus.active ? 'Update' : 'Timeline',
                      style: TextStyle(
                        color: job.status == JobStatus.active
                            ? c.accent
                            : c.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: job.status == JobStatus.active
                          ? c.accent
                          : c.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DocketToken extends StatelessWidget {
  const _DocketToken({
    required this.icon,
    required this.label,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: c.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? AppTheme.monoTextStyle(
                      fontSize: 11.5,
                      color: c.textSecondary,
                    )
                  : TextStyle(
                      fontSize: 11.5,
                      color: c.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

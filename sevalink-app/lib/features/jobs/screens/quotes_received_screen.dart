import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../data/models/quotation_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/quotation_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class QuotesReceivedScreen extends ConsumerWidget {
  final int jobId;
  final Map<String, dynamic> jobDetails;

  const QuotesReceivedScreen({
    super.key,
    required this.jobId,
    required this.jobDetails,
  });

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

  String _formatBudget(dynamic amount) {
    if (amount == null) return '0';
    final numVal = amount is double ? amount.toInt() : (amount as num).toInt();
    if (numVal >= 1000) {
      return '${(numVal / 1000).toStringAsFixed(numVal % 1000 == 0 ? 0 : 1)}K'
          .replaceAll('.0K', ',000');
    }
    return numVal.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.sevaColors;
    final quotesAsync = ref.watch(jobQuotationsProvider(jobId));

    Map<String, dynamic> resolvedDetails = jobDetails;
    if (resolvedDetails.isEmpty) {
      final user = ref.watch(authProvider).user;
      if (user != null) {
        final clientJobsAsync = ref.watch(
          clientJobsProvider(ClientJobsParams(clientId: user.id, status: 'ALL')),
        );
        resolvedDetails = clientJobsAsync.when(
          data: (jobs) => jobs.firstWhere(
            (job) => job['id'] == jobId,
            orElse: () => jobDetails,
          ),
          loading: () => jobDetails,
          error: (_, _) => jobDetails,
        );
      }
    }

    final subtitle = quotesAsync.whenOrNull(
      data: (quotes) {
        final activeCount =
            quotes.where((q) => q.status != 'REJECTED').length;
        return '$activeCount quote${activeCount == 1 ? '' : 's'} for your job';
      },
    );

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Quotes received',
        subtitle: subtitle,
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: RefreshIndicator(
        color: c.accent,
        onRefresh: () async {
          ref.invalidate(jobQuotationsProvider(jobId));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _buildJobHeader(c, resolvedDetails),
            ),
            quotesAsync.when(
              data: (quotes) {
                final activeQuotes =
                    quotes.where((q) => q.status != 'REJECTED').toList();
                if (activeQuotes.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: SevaEmptyState(
                        icon: LucideIcons.inbox,
                        title: 'No quotes received yet',
                        message:
                            'Workers nearby will send quotes once they review your job.',
                      ),
                    ),
                  );
                }
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildQuoteCard(context, c, activeQuotes[index]),
                    childCount: activeQuotes.length,
                  ),
                );
              },
              loading: () => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Center(
                    child: CircularProgressIndicator(color: c.accent),
                  ),
                ),
              ),
              error: (e, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: SevaEmptyState(
                    icon: LucideIcons.alertTriangle,
                    title: 'Could not load quotes',
                    message: e.toString(),
                    actionLabel: 'Retry',
                    onAction: () =>
                        ref.invalidate(jobQuotationsProvider(jobId)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobHeader(SevaLinkColors c, Map<String, dynamic> details) {
    final title = details['title']?.toString();
    final description = details['description']?.toString();
    final budgetMin = details['budgetMin'];
    final budgetMax = details['budgetMax'];
    final createdAt = details['createdAt']?.toString();
    final timeAgo = _timeAgo(createdAt);
    final hasBudget = budgetMin != null || budgetMax != null;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: SevaCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (title != null && title.isNotEmpty) ? title : 'Job #$jobId',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
            if (timeAgo.isNotEmpty || hasBudget) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (timeAgo.isNotEmpty)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.clock, color: c.textMuted, size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Posted $timeAgo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (timeAgo.isNotEmpty && hasBudget)
                    const SizedBox(width: 8),
                  if (hasBudget)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusTag,
                          ),
                        ),
                        child: Text(
                          'Rs. ${_formatBudget(budgetMin ?? 0)} - ${_formatBudget(budgetMax ?? budgetMin ?? 0)}',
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
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuoteCard(
    BuildContext context,
    SevaLinkColors c,
    Quotation quote,
  ) {
    final formatter = RegExp(r'\B(?=(\d{3})+(?!\d))');
    final formattedPrice = quote.proposedPrice
        .toInt()
        .toString()
        .replaceAllMapped(formatter, (m) => ',');

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 14),
      child: SevaCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SevaAvatar(
                  imageUrl: quote.workerAvatar,
                  name: quote.workerName,
                  radius: 26,
                  verified: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        quote.workerName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(LucideIcons.star, color: c.warning, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            quote.workerRating.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              ' (${quote.workerReviewCount})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const SevaStatusBadge(
                        label: 'Seva verified',
                        tone: SevaStatusTone.positive,
                        icon: LucideIcons.shieldCheck,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Rs. $formattedPrice',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    Text(
                      'Total',
                      style: TextStyle(
                        fontSize: 11,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(LucideIcons.clock, color: c.textMuted, size: 15),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Estimated time: ${quote.eta}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.cardBg2,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              ),
              child: Text(
                quote.message,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SevaButton(
                    label: 'Message',
                    icon: LucideIcons.messageSquare,
                    variant: SevaButtonVariant.secondary,
                    height: 44,
                    onPressed: () {
                      context.push(
                        '/client/chat/${quote.workerUserId}',
                        extra: {'name': quote.workerName},
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SevaButton(
                    label: 'View details',
                    icon: LucideIcons.eye,
                    height: 44,
                    onPressed: () {
                      context.push('/client/quote-details', extra: quote);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

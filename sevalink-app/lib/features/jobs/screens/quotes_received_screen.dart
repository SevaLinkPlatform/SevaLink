import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/quotation_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/quotation_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

enum _QuoteSort { recommended, lowestQuote, highestRated }

extension _QuoteSortX on _QuoteSort {
  String get label {
    switch (this) {
      case _QuoteSort.recommended:
        return 'Recommended';
      case _QuoteSort.lowestQuote:
        return 'Lowest quote';
      case _QuoteSort.highestRated:
        return 'Highest rated';
    }
  }
}

class QuotesReceivedScreen extends ConsumerStatefulWidget {
  final int jobId;
  final Map<String, dynamic> jobDetails;

  const QuotesReceivedScreen({
    super.key,
    required this.jobId,
    required this.jobDetails,
  });

  @override
  ConsumerState<QuotesReceivedScreen> createState() =>
      _QuotesReceivedScreenState();
}

class _QuotesReceivedScreenState extends ConsumerState<QuotesReceivedScreen> {
  _QuoteSort _sort = _QuoteSort.recommended;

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

  String _shortEta(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Flexible';
    return trimmed
        .replaceFirst(
          RegExp(r'^(within|approx\.?|approximately|around)\s+', caseSensitive: false),
          '',
        )
        .trim();
  }

  List<Quotation> _sortQuotes(
    List<Quotation> input,
    double? budgetMax,
  ) {
    final list = List<Quotation>.from(input);
    switch (_sort) {
      case _QuoteSort.lowestQuote:
        list.sort((a, b) => a.proposedPrice.compareTo(b.proposedPrice));
        break;
      case _QuoteSort.highestRated:
        list.sort((a, b) {
          final r = b.workerRating.compareTo(a.workerRating);
          return r != 0 ? r : a.proposedPrice.compareTo(b.proposedPrice);
        });
        break;
      case _QuoteSort.recommended:
        double score(Quotation q) {
          final withinBudget =
              budgetMax != null && budgetMax > 0 && q.proposedPrice <= budgetMax
                  ? 1.5
                  : 0.0;
          final ratingScore = q.workerRating;
          final pricePenalty = q.proposedPrice / 25000.0;
          return ratingScore + withinBudget - pricePenalty;
        }
        list.sort((a, b) => score(b).compareTo(score(a)));
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final quotesAsync = ref.watch(jobQuotationsProvider(widget.jobId));
    final profileExtra = ref.watch(authProvider).profileExtra;

    Map<String, dynamic> resolvedDetails = widget.jobDetails;
    if (resolvedDetails.isEmpty) {
      final user = ref.watch(authProvider).user;
      if (user != null) {
        final clientJobsAsync = ref.watch(
          clientJobsProvider(ClientJobsParams(clientId: user.id, status: 'ALL')),
        );
        resolvedDetails = clientJobsAsync.when(
          data: (jobs) => jobs.firstWhere(
            (job) => job['id'] == widget.jobId,
            orElse: () => widget.jobDetails,
          ),
          loading: () => widget.jobDetails,
          error: (_, _) => widget.jobDetails,
        );
      }
    }

    final jobLat =
        (resolvedDetails['latitude'] as num?)?.toDouble() ?? profileExtra.latitude;
    final jobLng = (resolvedDetails['longitude'] as num?)?.toDouble() ??
        profileExtra.longitude;
    final budgetMax = (resolvedDetails['budgetMax'] as num?)?.toDouble();

    final subtitle = quotesAsync.whenOrNull(
      data: (quotes) {
        final activeCount = quotes.where((q) => q.status != 'REJECTED').length;
        return '$activeCount quote${activeCount == 1 ? '' : 's'} received';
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
          ref.invalidate(jobQuotationsProvider(widget.jobId));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _buildJobHeader(c, resolvedDetails),
            ),
            SliverToBoxAdapter(
              child: _buildSortPills(c),
            ),
            quotesAsync.when(
              data: (quotes) {
                final activeQuotes =
                    quotes.where((q) => q.status != 'REJECTED').toList();
                final sorted = _sortQuotes(activeQuotes, budgetMax);

                if (sorted.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: SevaEmptyState(
                        icon: LucideIcons.inbox,
                        title: 'No quotes received yet',
                        message:
                            'Verified specialists nearby will send quotes once they review your job.',
                      ),
                    ),
                  );
                }

                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildQuoteCard(
                      context,
                      c,
                      sorted[index],
                      budgetMax: budgetMax,
                      jobLat: jobLat,
                      jobLng: jobLng,
                    ),
                    childCount: sorted.length,
                  ),
                );
              },
              loading: () => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: List.generate(
                      2,
                      (_) => const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: SevaCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SevaSkeleton(width: 170, height: 18),
                              SizedBox(height: 10),
                              SevaSkeleton(width: 120, height: 14),
                              SizedBox(height: 14),
                              SevaSkeleton(height: 44),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              error: (e, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: SevaEmptyState(
                    icon: LucideIcons.alertTriangle,
                    title: 'Could not load quotes',
                    message: e.toString(),
                    actionLabel: 'Retry',
                    onAction: () =>
                        ref.invalidate(jobQuotationsProvider(widget.jobId)),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _buildJobHeader(SevaLinkColors c, Map<String, dynamic> details) {
    final title = details['title']?.toString();
    final description = details['description']?.toString();
    final categoryName = (details['categoryName'] ?? 'General').toString();
    final createdAt = details['createdAt']?.toString();
    final timeAgo = _timeAgo(createdAt);
    final budgetText = _formatBudgetRange(
      details['budgetMin'],
      details['budgetMax'],
    );
    final trade = SevaTradeCatalog.match(categoryName);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: SevaCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Visually separated Job Title + trade mini-icon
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (title != null && title.isNotEmpty)
                            ? title
                            : 'Job #${widget.jobId}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 12),
            // Distinct [wallet] Rs. Min – Max budget capsule + posted time
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: c.accent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.wallet, color: c.accent, size: 14),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          budgetText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (timeAgo.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.clock, color: c.textMuted, size: 13),
                      const SizedBox(width: 5),
                      Text(
                        'Posted $timeAgo',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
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

  Widget _buildSortPills(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _QuoteSort.values.map((option) {
            final selected = _sort == option;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SevaTapScale(
                onTap: () => setState(() => _sort = option),
                child: AnimatedContainer(
                  duration: SevaMotion.fast,
                  curve: SevaMotion.easeOut,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? c.accent : c.cardBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? c.accent : c.border,
                    ),
                  ),
                  child: Text(
                    option.label,
                    style: TextStyle(
                      color: selected ? Colors.white : c.textSecondary,
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildQuoteCard(
    BuildContext context,
    SevaLinkColors c,
    Quotation quote, {
    double? budgetMax,
    double? jobLat,
    double? jobLng,
  }) {
    final withinBudget =
        budgetMax != null && budgetMax > 0 && quote.proposedPrice <= budgetMax;
    final formattedPrice = SevaCurrency.formatLkr(quote.proposedPrice);
    final distanceLabel = DistanceHelper.formatDistanceKm(
      jobLat,
      jobLng,
      quote.workerLatitude,
      quote.workerLongitude,
    );
    final fallbackArea = getApproximateLocation(quote.workerLocation);
    final locationToken = distanceLabel ??
        (fallbackArea.isNotEmpty ? fallbackArea : 'Colombo area');
    final etaToken = _shortEta(quote.eta);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SevaCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SevaAvatar(
                  imageUrl: quote.workerAvatar,
                  name: quote.workerName,
                  radius: 22,
                  verified: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        quote.workerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        quote.workerProfession,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (withinBudget) ...[
                              Tooltip(
                                message: 'Within budget',
                                child: Semantics(
                                  container: true,
                                  label: 'Within budget',
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: c.positiveBg,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      LucideIcons.checkCircle2,
                                      color: c.positive,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                            ],
                            Text(
                              formattedPrice,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: c.accent,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'per task',
                          style: TextStyle(
                            fontSize: 11,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Icon + token meta row
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _MetaToken(
                  icon: LucideIcons.star,
                  iconColor: c.warning,
                  label: quote.workerRating.toStringAsFixed(1),
                  suffix: ' (${quote.workerReviewCount})',
                ),
                _MetaToken(
                  icon: LucideIcons.mapPin,
                  iconColor: c.textMuted,
                  label: locationToken,
                ),
                _MetaToken(
                  icon: LucideIcons.clock,
                  iconColor: c.textMuted,
                  label: etaToken,
                ),
              ],
            ),
            if (quote.message.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.cardBg2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                ),
                child: Text(
                  quote.message.trim(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Tooltip(
                  message: 'Message specialist',
                  child: SevaTapScale(
                    onTap: () {
                      context.push(
                        '/client/chat/${quote.workerUserId}',
                        extra: {'name': quote.workerName},
                      );
                    },
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.cardBg2,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusControl,
                        ),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.messageSquare,
                            size: 17,
                            color: c.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Chat',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SevaButton(
                    label: 'View details',
                    icon: LucideIcons.arrowRight,
                    height: 42,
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

class _MetaToken extends StatelessWidget {
  const _MetaToken({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.suffix,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: iconColor),
        const SizedBox(width: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
        if (suffix != null)
          Text(
            suffix!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c.textMuted,
              fontSize: 12,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
      ],
    );
  }
}

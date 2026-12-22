import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/quotation_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/quotation_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class QuoteDetailsScreen extends ConsumerStatefulWidget {
  final Quotation quotation;

  const QuoteDetailsScreen({super.key, required this.quotation});

  @override
  ConsumerState<QuoteDetailsScreen> createState() => _QuoteDetailsScreenState();
}

class _QuoteDetailsScreenState extends ConsumerState<QuoteDetailsScreen> {
  bool _isLoading = false;

  Future<void> _acceptQuote() async {
    setState(() => _isLoading = true);
    try {
      await ref
          .read(quotationRepositoryProvider)
          .acceptQuotation(widget.quotation.id);
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Quote accepted'),
          backgroundColor: c.positive,
        ),
      );
      ref.invalidate(jobQuotationsProvider(widget.quotation.jobPostId));

      final user = ref.read(authProvider).user;
      if (user != null) {
        ref.invalidate(clientJobStatsProvider(user.id));
        ref.invalidate(clientJobsProvider);
      }

      context.go('/client/jobs/${widget.quotation.jobPostId}/timeline');
    } catch (e) {
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: c.danger),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _declineQuote() async {
    setState(() => _isLoading = true);
    try {
      await ref
          .read(quotationRepositoryProvider)
          .declineQuotation(widget.quotation.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Quote declined')),
      );
      ref.invalidate(jobQuotationsProvider(widget.quotation.jobPostId));

      final user = ref.read(authProvider).user;
      if (user != null) {
        ref.invalidate(clientJobStatsProvider(user.id));
        ref.invalidate(clientJobsProvider);
      }

      context.pop();
    } catch (e) {
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: c.danger),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final quote = widget.quotation;
    final profileExtra = ref.watch(authProvider).profileExtra;
    final formattedPrice = SevaCurrency.formatLkr(quote.proposedPrice);
    final distanceLabel = DistanceHelper.formatDistanceKm(
      profileExtra.latitude,
      profileExtra.longitude,
      quote.workerLatitude,
      quote.workerLongitude,
    );
    final fallbackLocation = getApproximateLocation(quote.workerLocation);
    final locationLabel = distanceLabel ??
        (fallbackLocation.isNotEmpty
            ? fallbackLocation
            : quote.workerLocation);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Quote details',
        subtitle: quote.jobTitle.isNotEmpty ? quote.jobTitle : null,
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Quoted Amount Highlight Card
            SevaCard(
              color: c.accentSoft,
              borderColor: c.accent.withValues(alpha: 0.3),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Quoted amount',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                        const SevaStatusBadge(
                          label: 'Payment protected',
                          tone: SevaStatusTone.positive,
                          icon: LucideIcons.shieldCheck,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        formattedPrice,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      Text(
                        'per task',
                        style: TextStyle(
                          fontSize: 13,
                          color: c.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.clock, color: c.accent, size: 15),
                          const SizedBox(width: 5),
                          Text(
                            quote.eta.isNotEmpty
                                ? quote.eta
                                : 'Flexible completion',
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      if (locationLabel.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.mapPin,
                              color: c.textSecondary,
                              size: 15,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              locationLabel,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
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
            const SizedBox(height: 14),

            // Specialist Summary Card
            SevaCard(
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
                        radius: 28,
                        verified: true,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              quote.workerName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              quote.workerProfession,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: c.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 10,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.star,
                                      color: c.warning,
                                      size: 14,
                                    ),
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
                                    Text(
                                      ' (${quote.workerReviewCount})',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.briefcase,
                                      color: c.textMuted,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${quote.workerExperienceYears} yrs',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                if (quote.workerTotalJobs > 0)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.checkCircle2,
                                        color: c.positive,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${quote.workerTotalJobs} jobs',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.textSecondary,
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (quote.workerSkills.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Divider(color: c.divider, height: 1),
                    const SizedBox(height: 12),
                    Text(
                      'Skills',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: quote.workerSkills
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .map((skill) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.cardBg2,
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusTag,
                            ),
                            border: Border.all(color: c.border),
                          ),
                          child: Text(
                            skill,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if (quote.workerBio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'About',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      quote.workerBio,
                      style: TextStyle(
                        fontSize: 13,
                        color: c.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      SevaButton(
                        label: 'Chat',
                        icon: LucideIcons.messageSquare,
                        variant: SevaButtonVariant.secondary,
                        fullWidth: false,
                        height: 42,
                        onPressed: () {
                          context.push(
                            '/client/chat/${quote.workerUserId}',
                            extra: {'name': quote.workerName},
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SevaButton(
                          label: 'View profile',
                          icon: LucideIcons.user,
                          variant: SevaButtonVariant.secondary,
                          height: 42,
                          onPressed: () {
                            context.push('/client/worker/${quote.workerId}');
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Message from Worker Card
            SevaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.messageSquare, color: c.accent, size: 17),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Proposal note',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.cardBg2,
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                    ),
                    child: Text(
                      quote.message.trim().isNotEmpty
                          ? '"${quote.message.trim()}"'
                          : 'No additional notes provided.',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Decision Action Buttons
            if (quote.status == 'ACCEPTED')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: c.positiveBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: c.positive.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.checkCircle2, color: c.positive, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Accepted',
                      style: TextStyle(
                        color: c.positive,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else if (quote.status == 'REJECTED')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: c.dangerBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: c.danger.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.x, color: c.danger, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Declined',
                      style: TextStyle(
                        color: c.danger,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 320) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SevaButton(
                          label: 'Accept quote',
                          icon: LucideIcons.checkCircle2,
                          loading: _isLoading,
                          onPressed: _isLoading ? null : _acceptQuote,
                        ),
                        const SizedBox(height: 10),
                        SevaButton(
                          label: 'Decline',
                          icon: LucideIcons.x,
                          variant: SevaButtonVariant.secondary,
                          onPressed: _isLoading ? null : _declineQuote,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(
                        child: SevaButton(
                          label: 'Decline',
                          icon: LucideIcons.x,
                          variant: SevaButtonVariant.secondary,
                          onPressed: _isLoading ? null : _declineQuote,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SevaButton(
                          label: 'Accept quote',
                          icon: LucideIcons.checkCircle2,
                          loading: _isLoading,
                          onPressed: _isLoading ? null : _acceptQuote,
                        ),
                      ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 14),

            // Protection Note
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.cardBg2,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                border: Border.all(color: c.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.info, size: 16, color: c.textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Accepting notifies the specialist immediately and unlocks live route tracking and dual-confirmed payment protection.',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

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
        final clientId = user.id;
        ref.invalidate(clientJobStatsProvider(clientId));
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
        final clientId = user.id;
        ref.invalidate(clientJobStatsProvider(clientId));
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
    final formatter = RegExp(r'\B(?=(\d{3})+(?!\d))');
    final formattedPrice = quote.proposedPrice
        .toInt()
        .toString()
        .replaceAllMapped(formatter, (m) => ',');

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Quote details',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Worker Profile Card
            SevaCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SevaAvatar(
                        imageUrl: quote.workerAvatar,
                        name: quote.workerName,
                        radius: 32,
                        verified: true,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              quote.workerName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              quote.workerProfession,
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.star,
                                  color: c.warning,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  quote.workerRating.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    ' (${quote.workerReviewCount} reviews)',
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
                            if (quote.workerLocation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.mapPin,
                                    color: c.textMuted,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      quote.workerLocation,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: c.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: c.divider, height: 1),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(LucideIcons.briefcase, color: c.accent, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Experience: ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          '${quote.workerExperienceYears} years',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (quote.workerTotalJobs > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.checkCircle2,
                          color: c.positive,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jobs completed: ',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${quote.workerTotalJobs}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: c.textSecondary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (quote.workerSkills.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Skills',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: quote.workerSkills.split(',').map((skill) {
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
                            skill.trim(),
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
                    const SizedBox(height: 14),
                    Text(
                      'About',
                      style: TextStyle(
                        fontSize: 14,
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
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quoted Amount Card
            SevaCard(
              color: c.accentSoft,
              borderColor: c.accent.withValues(alpha: 0.3),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(
                children: [
                  Text(
                    'Quoted amount',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rs. $formattedPrice',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.clock, color: c.accent, size: 15),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Estimated time: ${quote.eta}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: c.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Completion Time Info
            SevaCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: c.cardBg2,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusTag,
                          ),
                        ),
                        child: Icon(
                          LucideIcons.calendar,
                          color: c.textSecondary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Completion time',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              quote.eta,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'The worker estimates this job will be completed in approximately ${quote.eta}.',
                    style: TextStyle(
                      fontSize: 13,
                      color: c.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Message Info
            SevaCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusTag,
                          ),
                        ),
                        child: Icon(
                          LucideIcons.messageSquare,
                          color: c.accent,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Message from worker',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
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
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                    ),
                    child: Text(
                      '"${quote.message}"',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Action Buttons
            if (quote.status == 'ACCEPTED')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: c.positiveBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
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
              Row(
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
              ),
            const SizedBox(height: 16),

            // Note
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.cardBg2,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                border: Border.all(color: c.border),
              ),
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                  children: [
                    TextSpan(
                      text: 'Note: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const TextSpan(
                      text:
                          'Once you accept this quote, the worker will be notified and you can track the job progress. You can also chat with the worker to discuss further details.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            SevaButton(
              label: 'View full worker profile',
              icon: LucideIcons.user,
              variant: SevaButtonVariant.secondary,
              onPressed: () {
                context.push('/client/worker/${quote.workerId}');
              },
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

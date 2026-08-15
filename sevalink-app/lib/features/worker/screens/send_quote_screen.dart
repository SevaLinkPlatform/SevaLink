import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../data/models/job.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class SendQuoteScreen extends ConsumerStatefulWidget {
  final Job job;

  const SendQuoteScreen({super.key, required this.job});

  @override
  ConsumerState<SendQuoteScreen> createState() => _SendQuoteScreenState();
}

class _SendQuoteScreenState extends ConsumerState<SendQuoteScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _messageController = TextEditingController();
  final _timelineController = TextEditingController();

  int _selectedTimeline = 0; // 0=Hours, 1=Days, 2=Weeks
  bool _isSubmitting = false;
  bool _submitted = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final List<String> _timelineUnits = const ['Hours', 'Days', 'Weeks'];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: SevaMotion.enter,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: SevaMotion.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: SevaMotion.easeOut),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _amountController.dispose();
    _messageController.dispose();
    _timelineController.dispose();
    super.dispose();
  }

  Future<void> _submitQuote() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final dioClient = ref.read(dioClientProvider);
      final user = ref.read(authProvider).user;

      if (user == null) throw Exception('Not logged in');

      int workerId = 0;
      try {
        final meRes = await dioClient.dio.get('/workers/me');
        final status =
            meRes.data['status']?.toString().toUpperCase() ?? 'PENDING';
        if (status != 'VERIFIED') {
          final reason = meRes.data['rejectionReason']?.toString() ?? '';
          if (status == 'REJECTED') {
            throw Exception(
              'Cannot send quotes. Your worker account has been rejected by physical verification. Reason: $reason',
            );
          } else {
            throw Exception(
              'Cannot send quotes. Your worker account is pending physical verification.',
            );
          }
        }
        workerId = (meRes.data['id'] as num?)?.toInt() ?? 0;
      } catch (e) {
        if (e is Exception && e.toString().contains('Cannot send quotes')) {
          rethrow;
        }
        throw Exception(
          'Worker profile not found. Please complete your profile first.',
        );
      }

      if (workerId == 0) throw Exception('Worker profile not found');

      final eta =
          '${_timelineController.text} ${_timelineUnits[_selectedTimeline]}';

      await dioClient.dio.post(
        '/quotations',
        data: {
          'jobPost': {'id': widget.job.id},
          'worker': {'id': workerId},
          'proposedPrice': double.tryParse(_amountController.text) ?? 0,
          'message': _messageController.text.trim(),
          'eta': eta,
        },
      );

      ref.read(workerFeedProvider.notifier).refresh();

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitted = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      String errorMessage = e.toString().replaceAll('Exception: ', '');
      if (e is DioException && e.response?.data != null) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('message')) {
          errorMessage = data['message'].toString();
        } else if (data is String && data.isNotEmpty) {
          errorMessage = data;
        } else {
          errorMessage = 'Server error: $data';
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            errorMessage,
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: context.sevaColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    if (_submitted) return _buildSuccessScreen(context, c);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Send quote',
        subtitle: 'Submit your bid for this job',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildJobSummaryCard(c),
                  const SizedBox(height: 22),
                  _buildSectionLabel(c, 'Your quote amount *'),
                  const SizedBox(height: 8),
                  _buildAmountField(c),
                  const SizedBox(height: 6),
                  _buildBudgetHint(c),
                  const SizedBox(height: 22),
                  _buildSectionLabel(c, 'Estimated completion time *'),
                  const SizedBox(height: 8),
                  _buildTimelineRow(c),
                  const SizedBox(height: 22),
                  _buildSectionLabel(c, 'Your message to client *'),
                  const SizedBox(height: 8),
                  _buildMessageField(c),
                  const SizedBox(height: 22),
                  _buildTipsCard(c),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildSubmitBar(c),
    );
  }

  Widget _buildJobSummaryCard(SevaLinkColors c) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.briefcase, color: c.accent, size: 15),
              const SizedBox(width: 6),
              Text(
                'Job summary',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.job.title,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(LucideIcons.mapPin, color: c.textMuted, size: 14),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  widget.job.location,
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              Icon(LucideIcons.clock, color: c.textMuted, size: 14),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  widget.job.postedAt,
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusTag),
            ),
            child: Text(
              'Budget: Rs. ${widget.job.minBudget} - Rs. ${widget.job.maxBudget}',
              style: TextStyle(
                color: c.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(SevaLinkColors c, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
    );
  }

  InputDecoration _fieldDecoration(SevaLinkColors c, String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: c.textMuted,
        fontWeight: FontWeight.normal,
      ),
      filled: true,
      fillColor: c.inputFill,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.danger, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Widget _buildAmountField(SevaLinkColors c) {
    return TextFormField(
      controller: _amountController,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
        fontFeatures: AppTheme.tabularFigures,
      ),
      decoration: _fieldDecoration(c, 'Enter your quote amount').copyWith(
        prefixText: 'Rs. ',
        prefixStyle: TextStyle(
          color: c.accent,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
      validator: (val) {
        if (val == null || val.isEmpty) return 'Please enter your quote amount';
        final amount = int.tryParse(val);
        if (amount == null || amount <= 0) return 'Enter a valid amount';
        return null;
      },
    );
  }

  Widget _buildBudgetHint(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Icon(LucideIcons.info, size: 13, color: c.textMuted),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              'Client budget: Rs. ${widget.job.minBudget} - Rs. ${widget.job.maxBudget}',
              style: TextStyle(fontSize: 12, color: c.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineRow(SevaLinkColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _timelineController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
            fontFeatures: AppTheme.tabularFigures,
          ),
          decoration: _fieldDecoration(c, 'e.g. 3'),
          validator: (val) {
            if (val == null || val.isEmpty) return 'Required';
            return null;
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            border: Border.all(color: c.border, width: 1),
          ),
          child: Row(
            children: List.generate(_timelineUnits.length, (i) {
              final selected = _selectedTimeline == i;
              return Expanded(
                child: SevaTapScale(
                  onTap: () => setState(() => _selectedTimeline = i),
                  child: AnimatedContainer(
                    duration: SevaMotion.fast,
                    curve: SevaMotion.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? c.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _timelineUnits[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildMessageField(SevaLinkColors c) {
    return TextFormField(
      controller: _messageController,
      maxLines: 5,
      style: TextStyle(fontSize: 14, color: c.textPrimary, height: 1.5),
      decoration: _fieldDecoration(
        c,
        'Introduce yourself and explain why you are a good fit. Mention your experience, tools, and any questions...',
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) {
          return 'Please write a message to the client';
        }
        if (val.trim().length < 20) {
          return 'Message must be at least 20 characters';
        }
        return null;
      },
    );
  }

  Widget _buildTipsCard(SevaLinkColors c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.lightbulb, color: c.accent, size: 16),
              const SizedBox(width: 8),
              Text(
                'Tips for a clear quote',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildTip(c, 'Be competitive and realistic with your price'),
          _buildTip(c, 'Mention your relevant experience clearly'),
          _buildTip(c, 'Respond promptly when clients follow up'),
        ],
      ),
    );
  }

  Widget _buildTip(SevaLinkColors c, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(LucideIcons.checkCircle2, color: c.accent, size: 13),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitBar(SevaLinkColors c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SevaButton(
          label: 'Submit quote',
          icon: LucideIcons.send,
          loading: _isSubmitting,
          onPressed: _isSubmitting ? null : _submitQuote,
        ),
      ),
    );
  }

  Widget _buildSuccessScreen(BuildContext context, SevaLinkColors c) {
    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: c.positiveBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.checkCircle2,
                  color: c.positive,
                  size: 48,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Quote sent',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Your quote for "${widget.job.title}" has been sent. The client will review it and respond shortly.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              _buildSuccessStat(
                c,
                'Quote amount',
                'Rs. ${_amountController.text}',
                LucideIcons.wallet,
              ),
              const SizedBox(height: 10),
              _buildSuccessStat(
                c,
                'Estimated time',
                '${_timelineController.text} ${_timelineUnits[_selectedTimeline]}',
                LucideIcons.clock,
              ),
              const SizedBox(height: 28),
              SevaButton(
                label: 'Back to dashboard',
                onPressed: () => context.go('/worker/home'),
              ),
              const SizedBox(height: 10),
              SevaButton(
                label: 'View my jobs',
                variant: SevaButtonVariant.ghost,
                onPressed: () => context.go('/worker/home'),
              ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessStat(
    SevaLinkColors c,
    String label,
    String value,
    IconData icon,
  ) {
    return SevaCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusTag),
            ),
            child: Icon(icon, color: c.accent, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

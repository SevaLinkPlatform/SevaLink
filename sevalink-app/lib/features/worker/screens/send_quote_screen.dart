import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/utils/seva_currency.dart';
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

  static const List<String> _etaPresets = [
    'Within 2 hrs',
    'Today',
    'Tomorrow',
    'Custom',
  ];
  static const List<String> _timelineUnits = ['Hours', 'Days', 'Weeks'];

  String _selectedEtaPreset = 'Within 2 hrs';
  int _selectedTimeline = 0; // 0=Hours, 1=Days, 2=Weeks
  String? _selectedBudgetKey; // 'min' | 'mid' | 'max'
  bool _isSubmitting = false;
  bool _submitted = false;

  String? _fetchedKycStatus;
  String? _fetchedRejectionReason;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  int get _minBudget => widget.job.minBudget;
  int get _maxBudget =>
      widget.job.maxBudget > 0 ? widget.job.maxBudget : widget.job.minBudget;
  int get _midBudget => ((_minBudget + _maxBudget) / 2).round();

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

    Future.microtask(_checkKycFallback);
  }

  Future<void> _checkKycFallback() async {
    final stats = ref.read(workerFeedProvider).stats;
    if (stats.workerId != null) return;
    try {
      final dio = ref.read(dioClientProvider).dio;
      final res = await dio.get('/workers/me');
      if (!mounted) return;
      if (res.data is Map) {
        final rawStatus = res.data['status']?.toString();
        final rawReason = res.data['rejectionReason']?.toString();
        setState(() {
          _fetchedKycStatus = rawStatus?.trim().toUpperCase();
          _fetchedRejectionReason =
              (rawReason != null && rawReason.trim().isNotEmpty)
                  ? rawReason.trim()
                  : null;
        });
      }
    } catch (_) {
      // Non-fatal: fallback handled on submit
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _amountController.dispose();
    _messageController.dispose();
    _timelineController.dispose();
    super.dispose();
  }

  void _applyBudgetPreset(String key, int amount) {
    setState(() {
      _selectedBudgetKey = key;
      _amountController.text = amount.toString();
    });
  }

  void _syncBudgetSelection(String value) {
    final parsed = int.tryParse(value.trim());
    String? nextKey;
    if (parsed != null) {
      if (parsed == _minBudget) {
        nextKey = 'min';
      } else if (parsed == _midBudget) {
        nextKey = 'mid';
      } else if (parsed == _maxBudget) {
        nextKey = 'max';
      }
    }
    if (nextKey != _selectedBudgetKey) {
      setState(() => _selectedBudgetKey = nextKey);
    }
  }

  String _resolvedEta() {
    if (_selectedEtaPreset != 'Custom') {
      return _selectedEtaPreset;
    }
    return '${_timelineController.text.trim()} ${_timelineUnits[_selectedTimeline]}';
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
              'Cannot send quotes. Your account verification was rejected. Reason: $reason',
            );
          } else {
            throw Exception(
              'Cannot send quotes. Your account is pending physical verification.',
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

      final eta = _resolvedEta();

      await dioClient.dio.post(
        '/quotations',
        data: {
          'jobPost': {'id': widget.job.id},
          'worker': {'id': workerId},
          'proposedPrice': double.tryParse(_amountController.text.trim()) ?? 0,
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

    final stats = ref.watch(workerFeedProvider).stats;
    final effectiveStatus = (stats.workerId != null
            ? stats.status
            : (_fetchedKycStatus ?? 'VERIFIED'))
        .toUpperCase();
    final effectiveRejection = stats.workerId != null
        ? stats.rejectionReason
        : _fetchedRejectionReason;
    final isVerified = effectiveStatus == 'VERIFIED';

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
                  if (!isVerified) ...[
                    _buildKycGuardBanner(
                      c,
                      status: effectiveStatus,
                      rejectionReason: effectiveRejection,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildJobSummaryCard(c),
                  const SizedBox(height: 20),
                  _buildSectionLabel(c, 'Your quote amount *'),
                  if (_maxBudget > 0) ...[
                    const SizedBox(height: 8),
                    _buildBudgetPresets(c),
                  ],
                  const SizedBox(height: 10),
                  _buildAmountField(c),
                  const SizedBox(height: 6),
                  _buildBudgetHint(c),
                  const SizedBox(height: 20),
                  _buildSectionLabel(c, 'Availability / ETA *'),
                  const SizedBox(height: 8),
                  _buildEtaChips(c),
                  if (_selectedEtaPreset == 'Custom') ...[
                    const SizedBox(height: 10),
                    _buildCustomTimelineRow(c),
                  ],
                  const SizedBox(height: 20),
                  _buildSectionLabel(c, 'Your message to client *'),
                  const SizedBox(height: 8),
                  _buildMessageField(c),
                  const SizedBox(height: 20),
                  _buildTipsCard(c),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildSubmitBar(c, isVerified: isVerified),
    );
  }

  Widget _buildKycGuardBanner(
    SevaLinkColors c, {
    required String status,
    String? rejectionReason,
  }) {
    final isRejected = status == 'REJECTED';
    final fg = isRejected ? c.danger : c.warning;
    final bg = isRejected ? c.dangerBg : c.warningBg;
    final title = isRejected
        ? 'Verification rejected'
        : 'Verification required before quoting';
    final message = isRejected
        ? ((rejectionReason != null && rejectionReason.isNotEmpty)
            ? 'Reason: $rejectionReason'
            : 'Your verification was rejected. Update your profile to submit quotes.')
        : 'Your specialist profile is pending physical KYC verification. Quoting unlocks as soon as you are verified.';

    return SevaCard(
      color: bg,
      borderColor: fg.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
            child: Icon(
              isRejected ? LucideIcons.shieldAlert : LucideIcons.shieldCheck,
              size: 18,
              color: fg,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                SevaButton(
                  label: isRejected ? 'Update profile' : 'View profile',
                  icon: LucideIcons.user,
                  variant: SevaButtonVariant.secondary,
                  fullWidth: false,
                  height: 36,
                  onPressed: () => context.push('/worker/profile'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobSummaryCard(SevaLinkColors c) {
    final trade = SevaTradeCatalog.match(widget.job.category);
    final approxArea = getApproximateLocation(widget.job.location);
    final areaLabel =
        approxArea.isNotEmpty ? approxArea : widget.job.location;

    return SevaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(AppTheme.radiusTag),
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
                      widget.job.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trade.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (areaLabel.trim().isNotEmpty)
                _SummaryChip(icon: LucideIcons.mapPin, label: areaLabel),
              if (widget.job.postedAt.trim().isNotEmpty)
                _SummaryChip(
                  icon: LucideIcons.clock,
                  label: widget.job.postedAt,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusTag),
            ),
            child: Text(
              'Client budget: ${SevaCurrency.formatLkr(_minBudget)} – ${SevaCurrency.formatLkr(_maxBudget)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.monoTextStyle(
                color: c.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetPresets(SevaLinkColors c) {
    final items = [
      ('min', 'Min', _minBudget),
      ('mid', 'Midpoint', _midBudget),
      ('max', 'Max', _maxBudget),
    ];

    return Row(
      children: List.generate(items.length, (i) {
        final (key, title, amount) = items[i];
        final selected = _selectedBudgetKey == key;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == items.length - 1 ? 0 : 8),
            child: SevaTapScale(
              onTap: () => _applyBudgetPreset(key, amount),
              child: AnimatedContainer(
                duration: SevaMotion.fast,
                curve: SevaMotion.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: selected ? c.accentSoft : c.cardBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(
                    color: selected ? c.accent : c.border,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? c.accent : c.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        SevaCurrency.formatLkr(amount),
                        maxLines: 1,
                        style: AppTheme.monoTextStyle(
                          color: selected ? c.accent : c.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEtaChips(SevaLinkColors c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _etaPresets.map((preset) {
        final selected = _selectedEtaPreset == preset;
        return SevaTapScale(
          onTap: () => setState(() => _selectedEtaPreset = preset),
          child: AnimatedContainer(
            duration: SevaMotion.fast,
            curve: SevaMotion.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? c.accent : c.cardBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? c.accent : c.border,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  preset == 'Custom' ? LucideIcons.slidersHorizontal : LucideIcons.clock,
                  size: 13.5,
                  color: selected ? Colors.white : c.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  preset,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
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
      onChanged: _syncBudgetSelection,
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
        if (val == null || val.trim().isEmpty) {
          return 'Please enter your quote amount';
        }
        final amount = int.tryParse(val.trim());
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
              'Tap a preset above or enter a custom amount in Rs.',
              style: TextStyle(fontSize: 12, color: c.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomTimelineRow(SevaLinkColors c) {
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
            if (_selectedEtaPreset != 'Custom') return null;
            if (val == null || val.trim().isEmpty) return 'Required';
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
      maxLines: 4,
      style: TextStyle(fontSize: 14, color: c.textPrimary, height: 1.5),
      decoration: _fieldDecoration(
        c,
        'Explain your approach, tools, and what is included in your quote...',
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
      padding: const EdgeInsets.all(14),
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
              Expanded(
                child: Text(
                  'Tips for a strong quote',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildTip(c, 'Quote realistically for parts and labor'),
          _buildTip(c, 'State what is included and excluded clearly'),
          _buildTip(c, 'Pick an ETA you can reliably honor'),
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
                fontSize: 12.5,
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitBar(SevaLinkColors c, {required bool isVerified}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SevaButton(
          label: isVerified ? 'Submit quote' : 'Verification required',
          icon: isVerified ? LucideIcons.send : LucideIcons.lock,
          loading: _isSubmitting,
          onPressed: (_isSubmitting || !isVerified) ? null : _submitQuote,
        ),
      ),
    );
  }

  Widget _buildSuccessScreen(BuildContext context, SevaLinkColors c) {
    final amountNum = int.tryParse(_amountController.text.trim()) ?? 0;
    final etaText = _resolvedEta();

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: c.positiveBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.checkCircle2,
                    color: c.positive,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Quote sent',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your quote for "${widget.job.title}" has been sent. The client will review it shortly.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: c.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                _buildSuccessStat(
                  c,
                  'Quote amount',
                  SevaCurrency.formatLkr(amountNum),
                  LucideIcons.wallet,
                ),
                const SizedBox(height: 10),
                _buildSuccessStat(
                  c,
                  'Estimated arrival / ETA',
                  etaText,
                  LucideIcons.clock,
                ),
                const SizedBox(height: 24),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.monoTextStyle(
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
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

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
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import 'job_location_picker_screen.dart';

class _BudgetPreset {
  const _BudgetPreset(this.min, this.max);
  final int min;
  final int max;

  String get label =>
      '${SevaCurrency.formatLkr(min)} – ${SevaCurrency.formatLkr(max)}';
}

const List<_BudgetPreset> _kBudgetPresets = [
  _BudgetPreset(1500, 3000),
  _BudgetPreset(3000, 5000),
  _BudgetPreset(5000, 10000),
  _BudgetPreset(10000, 20000),
];

class PostJobScreen extends ConsumerStatefulWidget {
  const PostJobScreen({
    super.key,
    this.initialCategory,
    this.invitedWorkerId,
    this.invitedWorkerName,
  });

  final String? initialCategory;
  final int? invitedWorkerId;
  final String? invitedWorkerName;

  @override
  ConsumerState<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends ConsumerState<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();

  SevaTradeItem? _selectedTrade;
  String _urgency = 'FLEXIBLE';
  int? _selectedPresetIndex;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _budgetMinController = TextEditingController();
  final TextEditingController _budgetMaxController = TextEditingController();

  bool _isLoading = false;
  bool _isUploadingPhotos = false;
  double? _latitude;
  double? _longitude;
  final List<XFile> _selectedPhotos = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null &&
        widget.initialCategory!.trim().isNotEmpty) {
      _selectedTrade = SevaTradeCatalog.match(widget.initialCategory!);
    }
    final profileExtra = ref.read(authProvider).profileExtra;
    if (profileExtra.location.trim().isNotEmpty) {
      _locationController.text = profileExtra.location.trim();
    }
    _latitude = profileExtra.latitude;
    _longitude = profileExtra.longitude;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _budgetMinController.dispose();
    _budgetMaxController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 80);
    if (picked.isNotEmpty && mounted) {
      setState(() {
        _selectedPhotos.addAll(picked);
        if (_selectedPhotos.length > 5) {
          _selectedPhotos.removeRange(5, _selectedPhotos.length);
        }
      });
    }
  }

  void _applyBudgetPreset(int index) {
    final preset = _kBudgetPresets[index];
    setState(() {
      _selectedPresetIndex = index;
      _budgetMinController.text = preset.min.toString();
      _budgetMaxController.text = preset.max.toString();
    });
  }

  void _syncPresetSelectionFromInputs() {
    final minVal = int.tryParse(_budgetMinController.text.trim());
    final maxVal = int.tryParse(_budgetMaxController.text.trim());
    final matchIndex = _kBudgetPresets.indexWhere(
      (p) => p.min == minVal && p.max == maxVal,
    );
    final nextIndex = matchIndex >= 0 ? matchIndex : null;
    if (nextIndex != _selectedPresetIndex) {
      setState(() => _selectedPresetIndex = nextIndex);
    }
  }

  Future<void> _selectLocation() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => JobLocationPickerScreen(
          initialLocation: (_latitude != null && _longitude != null)
              ? LatLng(_latitude!, _longitude!)
              : null,
          initialAddress: _locationController.text.trim(),
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _latitude = result['latitude'] as double?;
        _longitude = result['longitude'] as double?;
        _locationController.text = (result['address'] ?? '').toString();
      });
    }
  }

  Future<void> _submitJob() async {
    final c = context.sevaColors;
    if (_selectedTrade == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a trade category'),
          backgroundColor: c.warning,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(clientJobsRepositoryProvider);
      final user = ref.read(authProvider).user;

      List<Map<String, dynamic>> serverCategories = const [];
      try {
        serverCategories = await ref.read(jobCategoriesProvider.future);
      } catch (_) {}

      final resolvedId = SevaTradeCatalog.resolveBackendCategoryId(
            _selectedTrade!.label,
            serverCategories,
          ) ??
          (SevaTradeCatalog.all.indexOf(_selectedTrade!) + 1);

      final uploadedPhotos = <String>[];
      if (_selectedPhotos.isNotEmpty) {
        if (mounted) setState(() => _isUploadingPhotos = true);
        for (final photo in _selectedPhotos) {
          final bytes = await photo.readAsBytes();
          final uploaded = await repository.uploadJobPhoto(
            photo.path,
            photo.name,
            bytes,
          );
          uploadedPhotos.add(uploaded);
        }
        if (mounted) setState(() => _isUploadingPhotos = false);
      }

      final jobData = <String, dynamic>{
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'locationName': _locationController.text.trim(),
        'latitude': _latitude,
        'longitude': _longitude,
        'category': {'id': resolvedId},
        'client': {'id': user?.id},
        'budgetMin': double.tryParse(_budgetMinController.text.trim()) ?? 0,
        'budgetMax': double.tryParse(_budgetMaxController.text.trim()) ?? 0,
        'status': 'OPEN',
        'urgency': _urgency,
      };

      await repository.createJob(
        jobData,
        invitedWorkerId: widget.invitedWorkerId,
        photos: uploadedPhotos,
      );

      ref.invalidate(clientJobsProvider);
      ref.invalidate(clientJobStatsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Job posted'),
          backgroundColor: c.positive,
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error posting job: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: c.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isUploadingPhotos = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    ref.watch(jobCategoriesProvider);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Post a job',
        subtitle: widget.invitedWorkerName != null
            ? 'Direct request for ${widget.invitedWorkerName}'
            : 'Describe your task and receive quotes',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.invitedWorkerId != null) ...[
                  _buildInviteBanner(c),
                  const SizedBox(height: 14),
                ],
                _buildSectionCard(
                  c: c,
                  title: 'Choose trade *',
                  subtitle: 'Select the specialist category for your job',
                  child: _buildTradeGrid(),
                ),
                const SizedBox(height: 14),
                _buildSectionCard(
                  c: c,
                  title: 'Job details *',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _titleController,
                        style: TextStyle(color: c.textPrimary, fontSize: 15),
                        decoration: _buildInputDecoration(
                          c,
                          'e.g., Fix kitchen electrical wiring',
                          labelText: 'Job title',
                        ),
                        validator: (val) =>
                            val == null || val.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        style: TextStyle(color: c.textPrimary, fontSize: 15),
                        decoration: _buildInputDecoration(
                          c,
                          'Describe the issue, access notes, or materials needed...',
                          labelText: 'Description',
                        ),
                        validator: (val) =>
                            val == null || val.trim().isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionCard(
                  c: c,
                  title: 'Urgency',
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildUrgencyPill(
                          c: c,
                          value: 'FLEXIBLE',
                          label: 'Flexible',
                          icon: LucideIcons.calendar,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildUrgencyPill(
                          c: c,
                          value: 'URGENT',
                          label: 'Urgent today',
                          icon: LucideIcons.zap,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionCard(
                  c: c,
                  title: 'Service location *',
                  trailing: SevaTapScale(
                    onTap: _selectLocation,
                    child: Text(
                      'Pick on map',
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  child: TextFormField(
                    controller: _locationController,
                    readOnly: true,
                    onTap: _selectLocation,
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    decoration: _buildInputDecoration(
                      c,
                      'Tap to select location on map',
                      prefixIcon: LucideIcons.mapPin,
                    ),
                    validator: (val) =>
                        val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionCard(
                  c: c,
                  title: 'Budget range (LKR)',
                  subtitle: 'Pick a quick preset or enter your own range',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(_kBudgetPresets.length, (i) {
                          final preset = _kBudgetPresets[i];
                          final selected = _selectedPresetIndex == i;
                          return SevaTapScale(
                            onTap: () => _applyBudgetPreset(i),
                            child: AnimatedContainer(
                              duration: SevaMotion.fast,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? c.accentSoft : c.cardBg2,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: selected ? c.accent : c.border,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Text(
                                preset.label,
                                style: TextStyle(
                                  color: selected ? c.accent : c.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _budgetMinController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _syncPresetSelectionFromInputs(),
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 15,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              decoration: _buildInputDecoration(
                                c,
                                'Min',
                                prefixText: 'Rs. ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _budgetMaxController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _syncPresetSelectionFromInputs(),
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 15,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              decoration: _buildInputDecoration(
                                c,
                                'Max',
                                prefixText: 'Rs. ',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionCard(
                  c: c,
                  title: 'Site photos (optional)',
                  subtitle: 'Up to 5 photos help specialists quote accurately',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_selectedPhotos.isNotEmpty) ...[
                        SizedBox(
                          height: 92,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedPhotos.length,
                            itemBuilder: (_, i) => Stack(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(right: 10),
                                  width: 92,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusControl,
                                    ),
                                    border: Border.all(color: c.border),
                                    image: DecorationImage(
                                      image: FileImage(
                                        File(_selectedPhotos[i].path),
                                      ),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 14,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _selectedPhotos.removeAt(i),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: c.canopyBg.withValues(alpha: 0.8),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.x,
                                        color: Colors.white,
                                        size: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      SevaTapScale(
                        onTap: _selectedPhotos.length < 5 ? _pickPhotos : null,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 12,
                          ),
                          decoration: BoxDecoration(
                            color: c.cardBg2,
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusControl,
                            ),
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.imagePlus,
                                size: 20,
                                color: _selectedPhotos.length < 5
                                    ? c.accent
                                    : c.textMuted,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  _selectedPhotos.isEmpty
                                      ? 'Upload photos (up to 5)'
                                      : _selectedPhotos.length >= 5
                                          ? 'Maximum 5 photos attached'
                                          : 'Add more photos (${_selectedPhotos.length}/5)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _selectedPhotos.length < 5
                                        ? c.textPrimary
                                        : c.textMuted,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SevaButton(
                  label: _isUploadingPhotos
                      ? 'Uploading photos...'
                      : 'Post job',
                  icon: LucideIcons.send,
                  loading: _isLoading,
                  onPressed: _isLoading ? null : _submitJob,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInviteBanner(SevaLinkColors c) {
    final name = widget.invitedWorkerName ?? 'selected specialist';
    return SevaCard(
      color: c.accentSoft,
      borderColor: c.accent.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(LucideIcons.userCheck, color: c.accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sending direct quote request to $name',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTradeGrid() {
    final items = SevaTradeCatalog.all;
    final firstRow = items.sublist(0, 4);
    final secondRow = items.sublist(4, 8);

    Widget buildRow(List<SevaTradeItem> rowItems) {
      return Row(
        children: [
          for (var i = 0; i < rowItems.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: SevaTradeTile(
                item: rowItems[i],
                iconSize: 30,
                selected: _selectedTrade?.key == rowItems[i].key,
                onTap: () => setState(() => _selectedTrade = rowItems[i]),
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      children: [
        buildRow(firstRow),
        const SizedBox(height: 8),
        buildRow(secondRow),
      ],
    );
  }

  Widget _buildUrgencyPill({
    required SevaLinkColors c,
    required String value,
    required String label,
    required IconData icon,
  }) {
    final selected = _urgency == value;
    final isUrgent = value == 'URGENT';
    final activeFg = isUrgent ? c.danger : c.accent;
    final activeBg = isUrgent ? c.dangerBg : c.accentSoft;

    return SevaTapScale(
      onTap: () => setState(() => _urgency = value),
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? activeBg : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? activeFg : c.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? activeFg : c.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? activeFg : c.textSecondary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required SevaLinkColors c,
    required String title,
    String? subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing,
              ],
            ],
          ),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.5,
                color: c.textMuted,
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  InputDecoration _buildInputDecoration(
    SevaLinkColors c,
    String hint, {
    String? labelText,
    IconData? prefixIcon,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: TextStyle(color: c.textSecondary, fontSize: 13.5),
      hintText: hint,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: c.accent, size: 18)
          : null,
      prefixText: prefixText,
      prefixStyle: TextStyle(
        color: c.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: c.inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.border, width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.border, width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        borderSide: BorderSide(color: c.danger, width: 1.2),
      ),
    );
  }
}

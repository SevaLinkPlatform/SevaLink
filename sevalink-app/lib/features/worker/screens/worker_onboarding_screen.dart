import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../jobs/screens/job_location_picker_screen.dart';

class WorkerOnboardingScreen extends ConsumerStatefulWidget {
  const WorkerOnboardingScreen({super.key});

  @override
  ConsumerState<WorkerOnboardingScreen> createState() =>
      _WorkerOnboardingScreenState();
}

class _WorkerOnboardingScreenState
    extends ConsumerState<WorkerOnboardingScreen> {
  int _currentStep = 1; // 1 = Trade selection, 2 = Profile details
  bool _isSaving = false;

  SevaTradeItem? _selectedTrade;
  String _rateType = 'PER_HOUR'; // 'PER_HOUR' | 'PER_TASK'

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();

  double? _latitude;
  double? _longitude;
  bool _isLoadingLocation = false;

  @override
  void initState() {
    super.initState();
    _detectCurrentLocation();
  }

  @override
  void dispose() {
    _locationController.dispose();
    _rateController.dispose();
    _bioController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _detectCurrentLocation() async {
    if (!mounted) return;
    setState(() => _isLoadingLocation = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _isLoadingLocation = false);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) setState(() => _isLoadingLocation = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _isLoadingLocation = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );

      _latitude = position.latitude;
      _longitude = position.longitude;

      final mapsService = GoogleMapsService();
      final address = await mapsService.reverseGeocode(
        position.latitude,
        position.longitude,
      );

      if (mounted && address != null && address.isNotEmpty) {
        setState(() {
          _locationController.text = address;
        });
      }
    } catch (e) {
      debugPrint('Error auto-detecting location: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingLocation = false);
      }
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

  Future<void> _saveOnboardingDetails() async {
    if (_selectedTrade == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a trade first.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final workerFeedNotifier = ref.read(workerFeedProvider.notifier);

      List<Map<String, dynamic>> serverCategories = const [];
      try {
        serverCategories = await ref.read(jobCategoriesProvider.future);
      } catch (_) {}

      final resolvedCategoryId = SevaTradeCatalog.resolveBackendCategoryId(
            _selectedTrade!.label,
            serverCategories,
          ) ??
          (SevaTradeCatalog.all.indexOf(_selectedTrade!) + 1);

      await workerFeedNotifier.updateWorkerProfile(
        fullName: ref.read(authProvider).user?.fullName ?? 'Specialist',
        phoneNumber: ref.read(authProvider).user?.phoneNumber ?? '',
        location: _locationController.text.trim(),
        bio: _bioController.text.trim(),
        skills: [_selectedTrade!.label],
        hourlyRate: _rateController.text.trim(),
        categoryId: resolvedCategoryId,
        latitude: _latitude,
        longitude: _longitude,
        experienceYears: int.tryParse(_experienceController.text.trim()) ?? 0,
        rateType: _rateType,
      );

      await workerFeedNotifier.refresh();
    } catch (e) {
      debugPrint('Error saving onboarding: $e');
      if (mounted) {
        String errorMessage = 'Error saving details: $e';
        if (e is DioException && e.response?.data != null) {
          final data = e.response?.data;
          if (data is Map && data.containsKey('message')) {
            errorMessage = data['message'].toString();
          } else {
            errorMessage = 'Server error: $data';
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: context.sevaColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: SevaMotion.medium,
          switchInCurve: SevaMotion.easeOut,
          switchOutCurve: SevaMotion.easeOut,
          child: KeyedSubtree(
            key: ValueKey(_currentStep),
            child: _currentStep == 1 ? _buildStep1(c) : _buildStep2(c),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator(SevaLinkColors c, int step) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: step >= 2 ? c.accent : c.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'Step $step of 2',
          style: AppTheme.monoTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: c.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildStep1(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepIndicator(c, 1),
          const SizedBox(height: 18),
          Text(
            'Choose your trade',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select your main specialization so nearby clients can find and invite you.',
            style: TextStyle(
              fontSize: 13.5,
              color: c.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 112,
              ),
              itemCount: SevaTradeCatalog.all.length,
              itemBuilder: (context, index) {
                final trade = SevaTradeCatalog.all[index];
                final isSelected = _selectedTrade?.key == trade.key;
                return SevaTradeTile(
                  item: trade,
                  selected: isSelected,
                  iconSize: 38,
                  onTap: () {
                    setState(() => _selectedTrade = trade);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          SevaButton(
            label: 'Continue',
            icon: LucideIcons.arrowRight,
            onPressed: _selectedTrade == null
                ? null
                : () => setState(() => _currentStep = 2),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(
    SevaLinkColors c, {
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
    String? prefixText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
      prefixIcon: Icon(icon, color: c.accent, size: 18),
      prefixText: prefixText,
      prefixStyle: TextStyle(
        color: c.accent,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: c.inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
    );
  }

  Widget _buildStep2(SevaLinkColors c) {
    final isHourly = _rateType == 'PER_HOUR';
    final selectedTrade = _selectedTrade;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SevaTapScale(
                  onTap: () => setState(() => _currentStep = 1),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(color: c.border),
                    ),
                    child: Icon(
                      LucideIcons.arrowLeft,
                      color: c.textPrimary,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: _buildStepIndicator(c, 2)),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Set up your profile',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Clients will see your trade, service area, and standard rate before inviting you.',
              style: TextStyle(
                fontSize: 13.5,
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
            if (selectedTrade != null) ...[
              const SizedBox(height: 14),
              SevaCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                color: c.accentSoft,
                borderColor: c.accent.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    SvgPicture.asset(
                      selectedTrade.svgAsset,
                      width: 28,
                      height: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        selectedTrade.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _currentStep = 1),
                      style: TextButton.styleFrom(
                        foregroundColor: c.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Change'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Work location *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _locationController,
              readOnly: true,
              onTap: _selectLocation,
              style: TextStyle(color: c.textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                c,
                hint: _isLoadingLocation
                    ? 'Retrieving current location...'
                    : 'Tap to select service area',
                icon: LucideIcons.mapPin,
                suffixIcon: _isLoadingLocation
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.accent,
                          ),
                        ),
                      )
                    : Icon(LucideIcons.chevronRight, color: c.textMuted, size: 18),
              ),
              validator: (val) =>
                  val == null || val.trim().isEmpty ? 'Work location is required' : null,
            ),
            const SizedBox(height: 18),
            Text(
              'Pricing model *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _RateTypeTile(
                    label: 'Per hour',
                    icon: LucideIcons.clock,
                    selected: isHourly,
                    onTap: () => setState(() => _rateType = 'PER_HOUR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RateTypeTile(
                    label: 'Per task',
                    icon: LucideIcons.checkSquare,
                    selected: !isHourly,
                    onTap: () => setState(() => _rateType = 'PER_TASK'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              isHourly ? 'Rate per hour (Rs.) *' : 'Rate per task (Rs.) *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _rateController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontFeatures: AppTheme.tabularFigures,
              ),
              decoration: _inputDecoration(
                c,
                hint: isHourly ? 'e.g., 2500' : 'e.g., 4500',
                icon: LucideIcons.banknote,
                prefixText: 'Rs. ',
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Rate is required';
                }
                final parsed = int.tryParse(val.trim());
                if (parsed == null || parsed <= 0) {
                  return 'Enter a valid amount';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            Text(
              'Experience (years) *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _experienceController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontFeatures: AppTheme.tabularFigures,
              ),
              decoration: _inputDecoration(
                c,
                hint: 'e.g., 5',
                icon: LucideIcons.briefcase,
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Experience is required';
                }
                final parsed = int.tryParse(val.trim());
                if (parsed == null || parsed < 0) {
                  return 'Enter valid years of experience';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            Text(
              'Bio / about me (optional)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _bioController,
              maxLines: 4,
              style: TextStyle(color: c.textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                c,
                hint: 'Describe your skills, tools, and experience...',
                icon: LucideIcons.fileText,
              ),
            ),
            const SizedBox(height: 28),
            SevaButton(
              label: 'Finish setup',
              icon: LucideIcons.check,
              loading: _isSaving,
              onPressed: _isSaving ? null : _saveOnboardingDetails,
            ),
          ],
        ),
      ),
    );
  }
}

class _RateTypeTile extends StatelessWidget {
  const _RateTypeTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return SevaTapScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.cardBg,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          border: Border.all(
            color: selected ? c.accent : c.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? c.accent : c.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? c.accent : c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

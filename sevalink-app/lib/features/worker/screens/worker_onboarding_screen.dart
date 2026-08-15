import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../providers/auth_provider.dart';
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
  int _currentStep = 1; // 1 = Category, 2 = Profile Details
  bool _isSaving = false;

  int? _selectedCategoryId;
  String? _selectedCategoryName;

  final List<Map<String, dynamic>> _categories = const [
    {'id': 1, 'name': 'Electrical', 'icon': Icons.bolt_rounded},
    {'id': 2, 'name': 'Plumbing', 'icon': Icons.water_drop_rounded},
    {'id': 3, 'name': 'Carpentry', 'icon': Icons.handyman_rounded},
    {'id': 4, 'name': 'Cleaning', 'icon': Icons.cleaning_services_rounded},
    {'id': 5, 'name': 'Painting', 'icon': Icons.format_paint_rounded},
    {'id': 6, 'name': 'General', 'icon': Icons.miscellaneous_services_rounded},
  ];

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

      LocationPermission permission = await Geolocator.checkPermission();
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
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _latitude = result['latitude'] as double?;
        _longitude = result['longitude'] as double?;
        _locationController.text = result['address'] ?? '';
      });
    }
  }

  Future<void> _saveOnboardingDetails() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category first.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final workerFeedNotifier = ref.read(workerFeedProvider.notifier);

      await workerFeedNotifier.updateWorkerProfile(
        fullName: ref.read(authProvider).user?.fullName ?? 'Worker',
        phoneNumber: ref.read(authProvider).user?.phoneNumber ?? '',
        location: _locationController.text.trim(),
        bio: _bioController.text.trim(),
        skills: [_selectedCategoryName ?? 'General'],
        hourlyRate: _rateController.text.trim(),
        categoryId: _selectedCategoryId,
        latitude: _latitude,
        longitude: _longitude,
        experienceYears: int.tryParse(_experienceController.text.trim()) ?? 0,
      );

      await workerFeedNotifier.refresh();
    } catch (e) {
      debugPrint('Error saving onboarding: $e');
      if (e is DioException) {
        debugPrint('Response data: ${e.response?.data}');
        debugPrint('Response status: ${e.response?.statusCode}');
      }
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

  Widget _buildStep1(SevaLinkColors c) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(
            'Choose your field',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              letterSpacing: -0.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Select your main category or specialization to continue. This helps match you with relevant jobs.',
            style: TextStyle(
              fontSize: 14,
              color: c.textSecondary,
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 128,
              ),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategoryId == cat['id'];
                return SevaTapScale(
                  onTap: () {
                    setState(() {
                      _selectedCategoryId = cat['id'] as int;
                      _selectedCategoryName = cat['name'] as String;
                    });
                  },
                  child: AnimatedContainer(
                    duration: SevaMotion.fast,
                    curve: SevaMotion.easeOut,
                    decoration: BoxDecoration(
                      color: isSelected ? c.accentSoft : c.cardBg,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(
                        color: isSelected ? c.accent : c.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? c.accent.withValues(alpha: 0.14)
                                : c.cardBg2,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusControl),
                          ),
                          child: Icon(
                            cat['icon'] as IconData,
                            size: 26,
                            color: isSelected ? c.accent : c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            cat['name'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? c.accent : c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SevaButton(
            label: 'Continue',
            icon: LucideIcons.arrowRight,
            onPressed: _selectedCategoryId == null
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
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
      prefixIcon: Icon(icon, color: c.accent, size: 18),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(LucideIcons.arrowLeft, color: c.textPrimary, size: 20),
                  onPressed: () => setState(() => _currentStep = 1),
                  tooltip: 'Back',
                ),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Set up your profile',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
                letterSpacing: -0.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Complete your details for ${_selectedCategoryName ?? "Worker"}. These details will be visible to clients.',
              style: TextStyle(
                fontSize: 14,
                color: c.textSecondary,
                height: 1.45,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            Text(
              'Work location *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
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
                    : 'Tap to select location',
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
                    : null,
              ),
              validator: (val) =>
                  val == null || val.isEmpty ? 'Work location is required' : null,
            ),
            const SizedBox(height: 18),
            Text(
              'Hourly rate (LKR) *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _rateController,
              keyboardType: TextInputType.number,
              style: TextStyle(color: c.textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                c,
                hint: 'e.g., 2500',
                icon: LucideIcons.banknote,
              ),
              validator: (val) =>
                  val == null || val.isEmpty ? 'Hourly rate is required' : null,
            ),
            const SizedBox(height: 18),
            Text(
              'Experience (years) *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _experienceController,
              keyboardType: TextInputType.number,
              style: TextStyle(color: c.textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                c,
                hint: 'e.g., 5',
                icon: LucideIcons.briefcase,
              ),
              validator: (val) {
                if (val == null || val.isEmpty) return 'Experience is required';
                if (int.tryParse(val) == null || int.parse(val) < 0) {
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
                fontWeight: FontWeight.w500,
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
                hint: 'Describe your skills, work experience, and expertise...',
                icon: LucideIcons.fileText,
              ),
            ),
            const SizedBox(height: 32),
            SevaButton(
              label: 'Finish setup',
              loading: _isSaving,
              onPressed: _isSaving ? null : _saveOnboardingDetails,
            ),
          ],
        ),
      ),
    );
  }
}

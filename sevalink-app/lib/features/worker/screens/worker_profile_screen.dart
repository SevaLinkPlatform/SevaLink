import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/worker_feed_provider.dart';
import '../../../providers/worker_jobs_list_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import '../../jobs/screens/job_location_picker_screen.dart';

class WorkerProfileScreen extends ConsumerStatefulWidget {
  final bool showBackButton;
  const WorkerProfileScreen({super.key, this.showBackButton = false});

  @override
  ConsumerState<WorkerProfileScreen> createState() =>
      _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends ConsumerState<WorkerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isEditing = false;
  bool _isSaving = false;
  File? _profileImage;

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _locationController;
  late final TextEditingController _bioController;
  late final TextEditingController _skillsController;
  late final TextEditingController _rateController;
  late final TextEditingController _experienceController;
  late final TextEditingController _categoryDisplayController;

  List<String> _skillTags = [];

  int? _selectedCategoryId;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String _selectedRateType = 'PER_HOUR';

  List<dynamic> _myReviews = [];
  bool _isLoadingReviews = false;

  @override
  void initState() {
    super.initState();
    final authState = ref.read(authProvider);
    final user = authState.user;
    final stats = ref.read(workerFeedProvider).stats;

    _nameController = TextEditingController(
      text: stats.fullName.isNotEmpty
          ? stats.fullName
          : (user?.fullName ?? 'Worker'),
    );
    _emailController =
        TextEditingController(text: user?.email ?? 'worker@sevalink.lk');
    _phoneController = TextEditingController(
      text: stats.phoneNumber.isNotEmpty
          ? stats.phoneNumber
          : (user?.phoneNumber ?? '+94 77 123 4567'),
    );
    _locationController = TextEditingController(
      text: stats.location.isNotEmpty ? stats.location : 'Colombo, Sri Lanka',
    );
    _bioController = TextEditingController(
      text: stats.bio.isNotEmpty
          ? stats.bio
          : 'Experienced electrician with 8+ years working on residential and commercial projects.',
    );
    _skillsController = TextEditingController();
    _rateController = TextEditingController(
      text: stats.hourlyRate.isNotEmpty ? stats.hourlyRate : '2,500',
    );
    _experienceController = TextEditingController(
      text: stats.experienceYears > 0 ? stats.experienceYears.toString() : '',
    );
    _categoryDisplayController = TextEditingController(
      text: stats.categoryName ?? 'Not set',
    );

    _skillTags = stats.skills.isNotEmpty
        ? List.from(stats.skills)
        : ['Electrician', 'AC Repair', 'Wiring'];

    _selectedCategoryId = stats.categoryId;
    _selectedLatitude = stats.latitude;
    _selectedLongitude = stats.longitude;
    _selectedRateType = stats.rateType.isNotEmpty ? stats.rateType : 'PER_HOUR';

    final extra = authState.profileExtra;
    if (extra.profileImagePath != null) {
      final file = File(extra.profileImagePath!);
      if (file.existsSync()) {
        _profileImage = file;
      }
    }

    Future.microtask(() async {
      if (!mounted) return;
      await ref.read(workerFeedProvider.notifier).refresh();
      if (!mounted) return;
      await _fetchMyReviews();
    });
  }

  Future<void> _fetchMyReviews() async {
    if (!mounted) return;
    setState(() => _isLoadingReviews = true);
    try {
      final stats = ref.read(workerFeedProvider).stats;
      if (stats.workerId == null) {
        if (mounted) setState(() => _isLoadingReviews = false);
        return;
      }
      final dio = ref.read(dioClientProvider).dio;
      final res = await dio.get('/reviews/worker/${stats.workerId}');
      if (mounted) {
        setState(() {
          _myReviews = res.data is List ? res.data as List : [];
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingReviews = false);
  }

  Future<void> _selectLocation() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => JobLocationPickerScreen(
          initialLocation:
              (_selectedLatitude != null && _selectedLongitude != null)
                  ? LatLng(_selectedLatitude!, _selectedLongitude!)
                  : null,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedLatitude = result['latitude'] as double?;
        _selectedLongitude = result['longitude'] as double?;
        _locationController.text = result['address'] ?? '';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _bioController.dispose();
    _skillsController.dispose();
    _rateController.dispose();
    _experienceController.dispose();
    _categoryDisplayController.dispose();
    super.dispose();
  }

  Future<void> _saveProfileImagePermanently(String tempPath) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final fileName = path.basename(tempPath);
      final savedImage = await File(tempPath).copy('${appDir.path}/$fileName');

      if (!mounted) return;
      setState(() => _profileImage = savedImage);

      final bytes = await savedImage.readAsBytes();
      if (!mounted) return;
      await ref.read(workerFeedProvider.notifier).uploadWorkerProfileImage(
            savedImage.path,
            fileName,
            bytes,
          );
      if (!mounted) return;
      ref.read(authProvider.notifier).updateProfileImage(savedImage.path);
    } catch (e) {
      debugPrint('Error saving profile image: $e');
    }
  }

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final c = context.sevaColors;
    await showModalBottomSheet(
      context: context,
      backgroundColor: c.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Profile picture',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (_profileImage != null)
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    child: Icon(LucideIcons.eye, color: c.accent, size: 18),
                  ),
                  title: const Text('View profile picture'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _viewProfileImage();
                  },
                ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  ),
                  child: Icon(LucideIcons.image, color: c.accent, size: 18),
                ),
                title: const Text('Choose from gallery'),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final picked = await picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 85,
                  );
                  if (picked != null && mounted) {
                    await _saveProfileImagePermanently(picked.path);
                  }
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  ),
                  child: Icon(LucideIcons.camera, color: c.accent, size: 18),
                ),
                title: const Text('Take a photo'),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final picked = await picker.pickImage(
                    source: ImageSource.camera,
                    imageQuality: 85,
                  );
                  if (picked != null && mounted) {
                    await _saveProfileImagePermanently(picked.path);
                  }
                },
              ),
              if (_profileImage != null)
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.dangerBg,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusControl),
                    ),
                    child: Icon(LucideIcons.trash2, color: c.danger, size: 18),
                  ),
                  title: Text(
                    'Remove photo',
                    style: TextStyle(color: c.danger),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    if (!mounted) return;
                    setState(() => _profileImage = null);
                    ref.read(authProvider.notifier).updateProfileImage(null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewProfileImage() {
    if (_profileImage == null) return;
    Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (ctx, anim, anim2) =>
            _FullScreenImageViewer(image: _profileImage!),
        transitionsBuilder: (ctx, animation, secAnim, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(workerFeedProvider.notifier).updateWorkerProfile(
            fullName: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            location: _locationController.text.trim(),
            bio: _bioController.text.trim(),
            skills: _skillTags,
            hourlyRate: _rateController.text.trim(),
            categoryId: _selectedCategoryId,
            latitude: _selectedLatitude,
            longitude: _selectedLongitude,
            experienceYears: int.tryParse(_experienceController.text.trim()) ?? 0,
            rateType: _selectedRateType,
          );

      if (!mounted) return;

      ref.read(authProvider.notifier).updateProfile(
            fullName: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            location: _locationController.text.trim(),
            bio: _bioController.text.trim(),
            hourlyRate: _rateController.text.trim(),
          );

      setState(() => _isEditing = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(LucideIcons.checkCircle2, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text('Profile updated successfully'),
              ),
            ],
          ),
          backgroundColor: context.sevaColors.positive,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    } catch (e) {
      debugPrint('Error updating profile: $e');
      if (e is DioException) {
        debugPrint('Response data: ${e.response?.data}');
      }
      if (!mounted) return;
      String errorMessage = 'Failed to update profile: $e';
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
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _addSkill(String skill) {
    final s = skill.trim();
    if (s.isNotEmpty && !_skillTags.contains(s)) {
      setState(() => _skillTags.add(s));
    }
    _skillsController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    ref.listen<WorkerFeedState>(workerFeedProvider, (previous, next) {
      if (!_isEditing) {
        final stats = next.stats;
        if (stats.fullName.isNotEmpty) _nameController.text = stats.fullName;
        if (stats.phoneNumber.isNotEmpty) {
          _phoneController.text = stats.phoneNumber;
        }
        if (stats.location.isNotEmpty) _locationController.text = stats.location;
        if (stats.bio.isNotEmpty) _bioController.text = stats.bio;
        if (stats.hourlyRate.isNotEmpty) _rateController.text = stats.hourlyRate;
        _experienceController.text =
            stats.experienceYears > 0 ? stats.experienceYears.toString() : '';
        _categoryDisplayController.text = stats.categoryName ?? 'Not set';
        setState(() {
          _selectedCategoryId = stats.categoryId;
          _selectedLatitude = stats.latitude;
          _selectedLongitude = stats.longitude;
          _selectedRateType =
              stats.rateType.isNotEmpty ? stats.rateType : 'PER_HOUR';
          _skillTags = stats.skills.isNotEmpty
              ? List.from(stats.skills)
              : ['Electrician', 'AC Repair', 'Wiring'];
        });
      }
    });

    final stats = ref.watch(workerFeedProvider).stats;
    final jobsState = ref.watch(workerJobsListProvider);
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;
    final rateUnit = SevaCurrency.formatRateUnit(stats.rateType);
    final categoryLabel = stats.categoryName != null && stats.categoryName!.isNotEmpty
        ? stats.categoryName!
        : 'Specialist';

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SevaCanopyHeader(
                greeting: _nameController.text.isNotEmpty
                    ? _nameController.text
                    : 'Specialist profile',
                subtitle: '$categoryLabel · $rateUnit',
                showBack: widget.showBackButton,
                trailingAction: SevaTapScale(
                  onTap: () => setState(() => _isEditing = !_isEditing),
                  child: Tooltip(
                    message: _isEditing ? 'Cancel edit' : 'Edit profile',
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2B2623),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF3A332F),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        _isEditing ? LucideIcons.x : LucideIcons.pencil,
                        color: const Color(0xFFFAF8F5),
                        size: 18,
                      ),
                    ),
                  ),
                ),
                overlappingBottom: _buildAvatarCard(c, stats),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  widget.showBackButton ? 40 : 108,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildVerificationStatusCard(c, stats),
                    const SizedBox(height: 16),
              _buildSection(c, 'Personal information', [
                _buildField(
                  c: c,
                  label: 'Full name',
                  controller: _nameController,
                  icon: LucideIcons.user,
                  enabled: _isEditing,
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 14),
                _buildField(
                  c: c,
                  label: 'Email address',
                  controller: _emailController,
                  icon: LucideIcons.mail,
                  enabled: false,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),
                _buildField(
                  c: c,
                  label: 'Phone number',
                  controller: _phoneController,
                  icon: LucideIcons.phone,
                  enabled: _isEditing,
                  keyboardType: TextInputType.phone,
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 14),
                _buildField(
                  c: c,
                  label: 'Location',
                  controller: _locationController,
                  icon: LucideIcons.mapPin,
                  enabled: false,
                  onTap: _isEditing ? _selectLocation : null,
                ),
              ]),
              const SizedBox(height: 16),
              _buildSection(c, 'Professional details', [
                if (_isEditing) ...[
                  _buildCategoryDropdownField(c),
                  const SizedBox(height: 14),
                ] else ...[
                  _buildField(
                    c: c,
                    label: 'Service category',
                    controller: _categoryDisplayController,
                    icon: LucideIcons.tag,
                    enabled: false,
                  ),
                  const SizedBox(height: 14),
                ],
                _buildField(
                  c: c,
                  label: 'Bio / about me',
                  controller: _bioController,
                  icon: LucideIcons.fileText,
                  enabled: _isEditing,
                  maxLines: 3,
                ),
                const SizedBox(height: 14),
                _buildField(
                  c: c,
                  label: 'Experience (years)',
                  controller: _experienceController,
                  icon: LucideIcons.briefcase,
                  enabled: _isEditing,
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (int.tryParse(v) == null || int.parse(v) < 0) {
                      return 'Enter valid years of experience';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _buildRateField(c),
                const SizedBox(height: 14),
                _buildSkillsSection(c),
              ]),
              const SizedBox(height: 16),
              _buildSection(c, 'Stats', [_buildStatsRow(c, stats, jobsState)]),
              const SizedBox(height: 16),
              SevaCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: SwitchListTile(
                  value: isDarkMode,
                  onChanged: (_) =>
                      ref.read(themeProvider.notifier).toggleTheme(),
                  title: Text(
                    'Dark mode',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    'Use dark warm-graphite surfaces',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                  secondary: Icon(LucideIcons.moon, color: c.accent, size: 20),
                  activeThumbColor: c.accent,
                ),
              ),
              const SizedBox(height: 16),
              if (!_isEditing) ...[
                _buildMyReviewsSection(c),
                const SizedBox(height: 20),
              ],
              if (_isEditing) ...[
                SevaButton(
                  label: 'Save changes',
                  loading: _isSaving,
                  onPressed: _isSaving ? null : _saveProfile,
                ),
                const SizedBox(height: 10),
                SevaButton(
                  label: 'Cancel',
                  variant: SevaButtonVariant.secondary,
                  onPressed: () => setState(() => _isEditing = false),
                ),
              ] else ...[
                _buildLogoutButton(c),
              ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationStatusCard(SevaLinkColors c, WorkerStats stats) {
    final normalized = stats.status.trim().toUpperCase();
    final isVerified = normalized == 'VERIFIED';
    final isRejected = normalized == 'REJECTED';
    final badgeTone = isVerified
        ? SevaStatusTone.positive
        : (isRejected ? SevaStatusTone.danger : SevaStatusTone.warning);
    final title = isVerified
        ? 'Identity verified'
        : (isRejected ? 'Verification rejected' : 'Verification pending');
    final subtitle = isVerified
        ? 'NIC and police clearance verified. You can quote on open requests.'
        : (isRejected
            ? (stats.rejectionReason?.isNotEmpty == true
                ? stats.rejectionReason!
                : 'Please review your submitted documents with support.')
            : 'Physical NIC verification is in review before quoting is enabled.');
    final icon = isVerified
        ? LucideIcons.shieldCheck
        : (isRejected ? LucideIcons.shieldAlert : LucideIcons.clock);
    final iconColor = isVerified
        ? c.positive
        : (isRejected ? c.danger : c.warning);
    final iconBg = isVerified
        ? c.positiveBg
        : (isRejected ? c.dangerBg : c.warningBg);

    return SevaCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    SevaStatusBadge(
                      label: normalized.isEmpty ? 'PENDING' : normalized,
                      tone: badgeTone,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarCard(SevaLinkColors c, WorkerStats stats) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          GestureDetector(
            onTap: _pickProfileImage,
            child: Stack(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.border, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _profileImage != null
                      ? Image.file(
                          _profileImage!,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        )
                      : (stats.profileImageUrl != null &&
                              stats.profileImageUrl!.isNotEmpty)
                          ? Image.network(
                              stats.profileImageUrl!,
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  _getInitials(_nameController.text),
                                  style: TextStyle(
                                    color: c.accent,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                _getInitials(_nameController.text),
                                style: TextStyle(
                                  color: c.accent,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBg, width: 1.5),
                    ),
                    child: const Icon(
                      LucideIcons.camera,
                      color: Colors.white,
                      size: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nameController.text,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const SevaStatusBadge(
                      label: 'Worker',
                      tone: SevaStatusTone.accent,
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.star_rounded, color: c.warning, size: 16),
                    Flexible(
                      child: Text(
                        stats.rating > 0
                            ? ' ${stats.rating.toStringAsFixed(1)}'
                            : ' —',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(LucideIcons.mapPin, size: 13, color: c.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _locationController.text.isNotEmpty
                            ? _locationController.text
                            : 'Colombo, Sri Lanka',
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(
    SevaLinkColors c,
    String title,
    List<Widget> children,
  ) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildField({
    required SevaLinkColors c,
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool enabled = true,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? prefix,
    VoidCallback? onTap,
  }) {
    final isFieldEnabled = enabled || onTap != null;
    final fillColor = isFieldEnabled ? c.inputFill : c.cardBg2;
    return TextFormField(
      controller: controller,
      enabled: isFieldEnabled,
      readOnly: onTap != null,
      onTap: onTap,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: TextStyle(
        fontSize: 14,
        color: c.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          icon,
          size: 18,
          color: isFieldEnabled ? c.accent : c.textMuted,
        ),
        prefixText: prefix,
        labelStyle: TextStyle(
          fontSize: 13,
          color: isFieldEnabled ? c.textSecondary : c.textMuted,
        ),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.border),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    );
  }

  Widget _buildCategoryDropdownField(SevaLinkColors c) {
    return DropdownButtonFormField<int>(
      initialValue: _selectedCategoryId,
      dropdownColor: c.cardBg,
      style: TextStyle(
        color: c.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      hint: Text(
        'Select a category',
        style: TextStyle(color: c.textMuted, fontSize: 13),
      ),
      decoration: InputDecoration(
        labelText: 'Service category',
        prefixIcon: Icon(LucideIcons.tag, size: 18, color: c.accent),
        filled: true,
        fillColor: c.inputFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
      ),
      items: const [
        DropdownMenuItem(value: 1, child: Text('Electrical')),
        DropdownMenuItem(value: 2, child: Text('Plumbing')),
        DropdownMenuItem(value: 3, child: Text('Carpentry')),
        DropdownMenuItem(value: 4, child: Text('Cleaning')),
        DropdownMenuItem(value: 5, child: Text('Painting')),
        DropdownMenuItem(value: 6, child: Text('Mechanic')),
        DropdownMenuItem(value: 7, child: Text('Gardener')),
        DropdownMenuItem(value: 8, child: Text('Technician')),
        DropdownMenuItem(value: 9, child: Text('General')),
      ],
      onChanged: (val) => setState(() => _selectedCategoryId = val),
      validator: (val) => val == null ? 'Required' : null,
    );
  }

  Widget _buildRateField(SevaLinkColors c) {
    final color = _isEditing ? c.accent : c.textMuted;
    final fillColor = _isEditing ? c.inputFill : c.cardBg2;
    final isPerTask = _selectedRateType.toUpperCase() == 'PER_TASK';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pricing model',
          style: TextStyle(fontSize: 13, color: c.textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildRateTypePill(c, label: 'Per hour', value: 'PER_HOUR'),
            _buildRateTypePill(c, label: 'Per task', value: 'PER_TASK'),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _rateController,
          enabled: _isEditing,
          keyboardType: TextInputType.number,
          style: TextStyle(
            fontSize: 14,
            color: c.textPrimary,
            fontWeight: FontWeight.w500,
            fontFeatures: AppTheme.tabularFigures,
          ),
          decoration: InputDecoration(
            labelText: isPerTask ? 'Task rate' : 'Hourly rate',
            suffixText: isPerTask ? 'per task' : 'per hour',
            suffixStyle: TextStyle(
              fontSize: 12,
              color: c.textMuted,
              fontWeight: FontWeight.w500,
            ),
            labelStyle: TextStyle(
              fontSize: 13,
              color: _isEditing ? c.textSecondary : c.textMuted,
            ),
            prefixIcon: Center(
              widthFactor: 1.0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Rs.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ),
            filled: true,
            fillColor: fillColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              borderSide: BorderSide(color: c.accent, width: 1.5),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildRateTypePill(
    SevaLinkColors c, {
    required String label,
    required String value,
  }) {
    final selected = _selectedRateType.toUpperCase() == value;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: ShapeDecoration(
        color: selected ? c.accentSoft : c.cardBg2,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? c.accent : c.border,
            width: selected ? 1.2 : 1,
          ),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? c.accent : c.textSecondary,
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
    if (!_isEditing) return pill;
    return SevaTapScale(
      onTap: () => setState(() => _selectedRateType = value),
      child: pill,
    );
  }

  Widget _buildSkillsSection(SevaLinkColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Skills / specializations',
          style: TextStyle(fontSize: 13, color: c.textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._skillTags.map((s) => _buildSkillChip(c, s)),
            if (_isEditing)
              SevaTapScale(
                onTap: _showAddSkillDialog,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: c.accent),
                    borderRadius: BorderRadius.circular(AppTheme.radiusTag),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 14, color: c.accent),
                      const SizedBox(width: 4),
                      Text(
                        'Add',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSkillChip(SevaLinkColors c, String skill) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(AppTheme.radiusTag),
        border: Border.all(color: c.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              skill,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_isEditing) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => setState(() => _skillTags.remove(skill)),
              child: Icon(LucideIcons.x, size: 13, color: c.accent),
            ),
          ],
        ],
      ),
    );
  }

  void _showAddSkillDialog() {
    final c = context.sevaColors;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        ),
        title: const Text('Add skill'),
        content: TextField(
          controller: _skillsController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. Plumbing, Painting',
          ),
          onSubmitted: (v) {
            _addSkill(v);
            Navigator.pop(context);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _addSkill(_skillsController.text);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              minimumSize: const Size(80, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              ),
            ),
            child: const Text('Add', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(
    SevaLinkColors c,
    WorkerStats stats,
    WorkerJobsListState jobsState,
  ) {
    final jobs = jobsState.jobs;
    final completedCount =
        jobs.where((j) => j.status == JobStatus.completed).length;
    final totalJobsCount = jobs.length;
    final completionRate = totalJobsCount > 0
        ? '${((completedCount / totalJobsCount) * 100).toInt()}%'
        : '100%';

    final ratingStr = stats.rating > 0 ? stats.rating.toStringAsFixed(1) : '—';
    final totalJobsStr = stats.totalJobs.toString();

    return Row(
      children: [
        Expanded(
          child: _buildStatItem(
            c,
            totalJobsStr,
            'Total jobs',
            LucideIcons.briefcase,
          ),
        ),
        _buildStatDivider(c),
        Expanded(
          child: _buildStatItem(
            c,
            ratingStr,
            'Avg rating',
            LucideIcons.star,
          ),
        ),
        _buildStatDivider(c),
        Expanded(
          child: _buildStatItem(
            c,
            completionRate,
            'Completion',
            LucideIcons.checkCircle2,
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(
    SevaLinkColors c,
    String value,
    String label,
    IconData icon,
  ) {
    return Column(
      children: [
        Icon(icon, color: c.accent, size: 20),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: c.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildStatDivider(SevaLinkColors c) {
    return Container(height: 46, width: 1, color: c.divider);
  }

  Widget _buildLogoutButton(SevaLinkColors c) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () async {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (dialogCtx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              ),
              title: const Text('Log out'),
              content:
                  const Text('Are you sure you want to log out of SevaLink?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, true),
                  child: Text('Log out', style: TextStyle(color: c.danger)),
                ),
              ],
            ),
          );
          if (confirm == true && mounted) {
            await ref.read(authProvider.notifier).logout();
          }
        },
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: c.danger),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          ),
        ),
        icon: Icon(LucideIcons.logOut, color: c.danger, size: 18),
        label: Text(
          'Log out',
          style: TextStyle(color: c.danger, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'W';
  }

  Widget _buildMyReviewsSection(SevaLinkColors c) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'My reviews',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (_myReviews.isNotEmpty) ...[
                const SizedBox(width: 8),
                SevaStatusBadge(
                  label: '${_myReviews.length}',
                  tone: SevaStatusTone.accent,
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoadingReviews)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  color: c.accent,
                  strokeWidth: 2,
                ),
              ),
            )
          else if (_myReviews.isEmpty)
            const SevaEmptyState(
              icon: LucideIcons.messageSquare,
              title: 'No reviews yet',
              message: 'Complete jobs to receive reviews',
            )
          else
            Column(
              children:
                  _myReviews.map((r) => _buildMyReviewCard(c, r)).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildMyReviewCard(SevaLinkColors c, dynamic review) {
    final client = review['client'] as Map? ?? {};
    final clientName = client['fullName'] as String? ?? 'Client';
    final rating = (review['rating'] as num?)?.toInt() ?? 0;
    final comment = review['comment'] as String? ?? '';
    final tagsRaw = review['tags'] as String? ?? '';
    final tags = tagsRaw
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final createdAt = review['createdAt'] as String?;
    final dateLabel = _formatReviewDate(createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SevaAvatar(name: clientName, radius: 17),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clientName,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        ...List.generate(
                          5,
                          (i) => Icon(
                            i < rating
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: c.warning,
                            size: 13,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            dateLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: c.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: ShapeDecoration(
                        color: c.accentSoft,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: c.accent,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatReviewDate(String? isoDate) {
    if (isoDate == null) return '';
    try {
      final dt = DateTime.parse(isoDate);
      final diff = DateTime.now().difference(dt);
      if (diff.inDays >= 365) return '${(diff.inDays / 365).floor()} yr ago';
      if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()} mo ago';
      if (diff.inDays >= 1) {
        return '${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
      }
      if (diff.inHours >= 1) return '${diff.inHours} hr ago';
      if (diff.inMinutes >= 1) return '${diff.inMinutes} min ago';
      return 'Just now';
    } catch (_) {
      return '';
    }
  }
}

class _FullScreenImageViewer extends StatefulWidget {
  final File image;
  const _FullScreenImageViewer({required this.image});

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformationController =
      TransformationController();
  late AnimationController _animationController;
  Animation<Matrix4>? _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    )..addListener(() {
        _transformationController.value = _animation!.value;
      });
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _onDoubleTap(TapDownDetails details) {
    final isZoomedIn =
        _transformationController.value != Matrix4.identity();
    if (isZoomedIn) {
      _animation = Matrix4Tween(
        begin: _transformationController.value,
        end: Matrix4.identity(),
      ).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
      );
      _animationController.forward(from: 0);
    } else {
      final position = details.localPosition;
      final x = -position.dx * 1.5;
      final y = -position.dy * 1.5;
      final zoomed = Matrix4.identity()
        ..translateByDouble(x, y, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1.0, 1.0);
      _animation = Matrix4Tween(
        begin: _transformationController.value,
        end: zoomed,
      ).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
      );
      _animationController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.x, color: Colors.white, size: 20),
          ),
        ),
        title: const Text(
          'Profile picture',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: GestureDetector(
        onDoubleTapDown: _onDoubleTap,
        onDoubleTap: () {},
        child: Center(
          child: InteractiveViewer(
            transformationController: _transformationController,
            minScale: 0.8,
            maxScale: 5.0,
            child: Hero(
              tag: 'profile_image',
              child: Image.file(widget.image, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

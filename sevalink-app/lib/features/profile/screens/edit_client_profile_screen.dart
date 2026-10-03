import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_profile_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class EditClientProfileScreen extends ConsumerStatefulWidget {
  const EditClientProfileScreen({super.key});

  @override
  ConsumerState<EditClientProfileScreen> createState() =>
      _EditClientProfileScreenState();
}

class _EditClientProfileScreenState
    extends ConsumerState<EditClientProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  bool _isLoading = false;
  File? _profileImage;
  bool _isUploadingProfileImage = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();

    final profileState = ref.read(clientProfileProvider);
    profileState.whenData((profile) {
      _nameController.text = profile.fullName;
      _emailController.text = profile.email;
      _phoneController.text = profile.phoneNumber;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickAndCropImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked == null || !mounted) return;

    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop photo',
          toolbarColor: AppTheme.primaryColor,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppTheme.primaryColor,
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(
          title: 'Crop photo',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );
    if (cropped == null || !mounted) return;

    setState(() {
      _profileImage = File(cropped.path);
      _isUploadingProfileImage = true;
    });

    try {
      final xfile = XFile(cropped.path);
      await ref.read(clientProfileProvider.notifier).uploadProfileImage(xfile);
    } finally {
      if (mounted) setState(() => _isUploadingProfileImage = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final currentLocation =
          ref.read(clientProfileProvider).asData?.value.location ??
              ref.read(authProvider).profileExtra.location;

      await ref.read(clientProfileProvider.notifier).updateProfile(
            fullName: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            location: currentLocation,
          );

      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Profile updated'),
          backgroundColor: c.positive,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          ),
        ),
      );
      context.go('/client/profile');
    } catch (e) {
      if (!mounted) return;
      final c = context.sevaColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile: $e'),
          backgroundColor: c.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final profileState = ref.watch(clientProfileProvider);
    String? networkImageUrl;
    profileState.whenData((profile) {
      networkImageUrl = profile.profileImageUrl;
    });

    final displayName =
        _nameController.text.isNotEmpty ? _nameController.text : 'User';

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              SevaCanopyHeader(
                greeting: 'Edit profile',
                subtitle: 'Keep your contact details up to date',
                showBack: true,
                onBack: () => context.pop(),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
              // Avatar Card
              SevaCard(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap:
                            _isUploadingProfileImage ? null : _pickAndCropImage,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            if (_isUploadingProfileImage)
                              Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  color: c.accentSoft,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.border),
                                ),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: c.accent,
                                    strokeWidth: 2.5,
                                  ),
                                ),
                              )
                            else if (_profileImage != null)
                              Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.file(
                                  _profileImage!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              SevaAvatar(
                                imageUrl: networkImageUrl,
                                name: displayName,
                                radius: 44,
                              ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: _isUploadingProfileImage
                                      ? c.textMuted
                                      : c.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.cardBg,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.camera,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tap to change profile photo',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Form Fields Card
              SevaCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFormField(
                      c: c,
                      icon: LucideIcons.user,
                      label: 'Full name',
                      controller: _nameController,
                      validator: (val) =>
                          val == null || val.isEmpty ? 'Name is required' : null,
                    ),
                    Divider(height: 24, color: c.divider),
                    _buildFormField(
                      c: c,
                      icon: LucideIcons.mail,
                      label: 'Email address',
                      controller: _emailController,
                      readOnly: true,
                    ),
                    Divider(height: 24, color: c.divider),
                    _buildFormField(
                      c: c,
                      icon: LucideIcons.phone,
                      label: 'Phone number',
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      validator: (val) {
                        if (val == null || val.isEmpty) {
                          return 'Phone is required';
                        }
                        if (val.length != 10 ||
                            !RegExp(r'^[0-9]+$').hasMatch(val)) {
                          return 'Phone number must be exactly 10 digits';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              SevaButton(
                label: _isLoading ? 'Saving...' : 'Save changes',
                loading: _isLoading,
                onPressed: _isLoading ? null : _saveProfile,
              ),
              const SizedBox(height: 10),
              SevaButton(
                label: 'Cancel',
                variant: SevaButtonVariant.ghost,
                onPressed: () => context.pop(),
              ),
              const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormField({
    required SevaLinkColors c,
    required IconData icon,
    required String label,
    required TextEditingController controller,
    bool readOnly = false,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: c.textMuted),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          validator: validator,
          keyboardType: keyboardType,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: readOnly ? c.textMuted : c.textPrimary,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: readOnly ? c.cardBg2 : c.inputFill,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              borderSide: BorderSide(color: c.danger),
            ),
          ),
        ),
      ],
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/client_jobs_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';
import 'job_location_picker_screen.dart';

class PostJobScreen extends ConsumerStatefulWidget {
  const PostJobScreen({super.key});

  @override
  ConsumerState<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends ConsumerState<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedCategory;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _budgetMinController = TextEditingController();
  final TextEditingController _budgetMaxController = TextEditingController();

  bool _isLoading = false;
  double? _latitude;
  double? _longitude;
  final List<XFile> _selectedPhotos = [];

  final List<Map<String, dynamic>> _categories = [
    {'id': 1, 'name': 'Electrical'},
    {'id': 2, 'name': 'Plumbing'},
    {'id': 3, 'name': 'Carpentry'},
    {'id': 4, 'name': 'Cleaning'},
    {'id': 5, 'name': 'Painting'},
    {'id': 6, 'name': 'General'},
  ];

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

  Future<void> _submitJob() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(clientJobsRepositoryProvider);
      final user = ref.read(authProvider).user;
      final categoryId =
          _categories.firstWhere((c) => c['name'] == _selectedCategory)['id'];

      final jobData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'locationName': _locationController.text.trim(),
        'latitude': _latitude,
        'longitude': _longitude,
        'category': {'id': categoryId},
        'client': {'id': user?.id},
        'budgetMin': double.tryParse(_budgetMinController.text.trim()) ?? 0,
        'budgetMax': double.tryParse(_budgetMaxController.text.trim()) ?? 0,
        'status': 'OPEN',
        'urgency': 'FLEXIBLE',
      };

      await repository.createJob(jobData);

      ref.invalidate(clientJobsProvider);
      ref.invalidate(clientJobStatsProvider);

      if (mounted) {
        final c = context.sevaColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Job posted'),
            backgroundColor: c.positive,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        final c = context.sevaColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error posting job: $e'),
            backgroundColor: c.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Post a job',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionContainer(
                  c: c,
                  title: 'Service category *',
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    dropdownColor: c.cardBg,
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    hint: Text(
                      'Select a category',
                      style: TextStyle(color: c.textMuted, fontSize: 15),
                    ),
                    decoration: _buildInputDecoration(c, ''),
                    items: _categories.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat['name'],
                        child: Text(
                          cat['name'],
                          style: TextStyle(color: c.textPrimary, fontSize: 15),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedCategory = val),
                    validator: (val) => val == null ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionContainer(
                  c: c,
                  title: 'Job title *',
                  child: TextFormField(
                    controller: _titleController,
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    decoration: _buildInputDecoration(
                      c,
                      'e.g., Fix kitchen electrical wiring',
                    ),
                    validator: (val) =>
                        val == null || val.isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionContainer(
                  c: c,
                  title: 'Description *',
                  child: TextFormField(
                    controller: _descriptionController,
                    maxLines: 4,
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    decoration: _buildInputDecoration(
                      c,
                      'Describe the work you need done in detail...',
                    ),
                    validator: (val) =>
                        val == null || val.isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionContainer(
                  c: c,
                  title: 'Location *',
                  child: TextFormField(
                    controller: _locationController,
                    readOnly: true,
                    onTap: _selectLocation,
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    decoration: _buildInputDecoration(
                      c,
                      'Tap to select location',
                      prefixIcon: LucideIcons.mapPin,
                    ),
                    validator: (val) =>
                        val == null || val.isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionContainer(
                  c: c,
                  title: 'Budget range',
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _budgetMinController,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: c.textPrimary, fontSize: 15),
                          decoration: _buildInputDecoration(
                            c,
                            'Min',
                            prefixText: 'Rs. ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _budgetMaxController,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: c.textPrimary, fontSize: 15),
                          decoration: _buildInputDecoration(
                            c,
                            'Max',
                            prefixText: 'Rs. ',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildSectionContainer(
                  c: c,
                  title: 'Add photos (optional)',
                  child: Column(
                    children: [
                      if (_selectedPhotos.isNotEmpty) ...[
                        SizedBox(
                          height: 96,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedPhotos.length,
                            itemBuilder: (_, i) => Stack(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(right: 10),
                                  width: 96,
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
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.x,
                                        color: Colors.white,
                                        size: 14,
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
                      GestureDetector(
                        onTap: _selectedPhotos.length < 5 ? _pickPhotos : null,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: c.cardBg2,
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusControl,
                            ),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                LucideIcons.image,
                                size: 28,
                                color: _selectedPhotos.length < 5
                                    ? c.textSecondary
                                    : c.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _selectedPhotos.isEmpty
                                    ? 'Tap to upload photos (max 5)'
                                    : _selectedPhotos.length >= 5
                                        ? 'Maximum 5 photos'
                                        : 'Add more photos (${_selectedPhotos.length}/5)',
                                style: TextStyle(
                                  color: _selectedPhotos.length < 5
                                      ? c.textSecondary
                                      : c.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SevaButton(
                  label: 'Post job',
                  loading: _isLoading,
                  onPressed: _isLoading ? null : _submitJob,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionContainer({
    required SevaLinkColors c,
    required String title,
    required Widget child,
  }) {
    return SevaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  InputDecoration _buildInputDecoration(
    SevaLinkColors c,
    String hint, {
    IconData? prefixIcon,
    String? prefixText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: c.textMuted, size: 18)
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

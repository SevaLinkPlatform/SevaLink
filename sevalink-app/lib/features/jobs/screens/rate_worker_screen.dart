import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

const List<String> _kComplimentTags = [
  'Punctual',
  'Neat workmanship',
  'Transparent pricing',
  'Courteous',
];

class RateWorkerScreen extends ConsumerStatefulWidget {
  final int workerId;
  final int jobId;
  final String? workerName;

  const RateWorkerScreen({
    super.key,
    required this.workerId,
    required this.jobId,
    this.workerName,
  });

  @override
  ConsumerState<RateWorkerScreen> createState() => _RateWorkerScreenState();
}

class _RateWorkerScreenState extends ConsumerState<RateWorkerScreen>
    with TickerProviderStateMixin {
  int _rating = 0;
  final Set<String> _selectedTags = <String>{};
  final _commentController = TextEditingController();
  bool _isLoading = false;
  bool _isCheckingReview = true;
  bool _hasAlreadyReviewed = false;
  final List<File> _selectedPhotos = [];
  bool _isUploadingPhotos = false;

  late List<AnimationController> _starControllers;
  late List<Animation<double>> _starScales;

  static const int _maxChars = 300;

  @override
  void initState() {
    super.initState();
    _starControllers = List.generate(
      5,
      (i) => AnimationController(
        vsync: this,
        duration: SevaMotion.medium,
      ),
    );
    _starScales = _starControllers.map((ctrl) {
      return Tween<double>(begin: 1.0, end: 1.22).animate(
        CurvedAnimation(parent: ctrl, curve: SevaMotion.easeOut),
      );
    }).toList();
    _checkIfAlreadyReviewed();
  }

  @override
  void dispose() {
    for (final ctrl in _starControllers) {
      ctrl.dispose();
    }
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _checkIfAlreadyReviewed() async {
    try {
      final user = ref.read(authProvider).user;
      final dio = ref.read(dioClientProvider).dio;
      final res = await dio.get(
        '/reviews/check',
        queryParameters: {'clientId': user?.id, 'jobId': widget.jobId},
      );
      if (!mounted) return;
      setState(() {
        _hasAlreadyReviewed = res.data['hasReviewed'] == true;
        _isCheckingReview = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCheckingReview = false);
    }
  }

  void _onStarTap(int starIndex) {
    setState(() => _rating = starIndex + 1);
    for (int i = 0; i <= starIndex; i++) {
      _starControllers[i].forward().then((_) {
        if (mounted) _starControllers[i].reverse();
      });
    }
  }

  void _toggleTag(String tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    });
  }

  String get _ratingLabel {
    switch (_rating) {
      case 1:
        return 'Terrible';
      case 2:
        return 'Poor';
      case 3:
        return 'Average';
      case 4:
        return 'Good';
      case 5:
        return 'Excellent';
      default:
        return 'Tap a star to rate';
    }
  }

  Color _ratingColor(SevaLinkColors c) {
    switch (_rating) {
      case 1:
        return c.danger;
      case 2:
      case 3:
        return c.warning;
      case 4:
      case 5:
        return c.positive;
      default:
        return c.textMuted;
    }
  }

  Future<void> _pickPhotos() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 80);
    if (picked.isNotEmpty && mounted) {
      final remaining = 5 - _selectedPhotos.length;
      final toAdd = picked.take(remaining).map((x) => File(x.path)).toList();
      setState(() => _selectedPhotos.addAll(toAdd));
    }
  }

  void _removePhoto(int index) {
    setState(() => _selectedPhotos.removeAt(index));
  }

  Future<List<String>> _uploadPhotos() async {
    final dio = ref.read(dioClientProvider).dio;
    final List<String> fileNames = [];
    for (final photo in _selectedPhotos) {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          photo.path,
          filename: photo.path.split('/').last,
        ),
      });
      final res = await dio.post('/reviews/upload-photo', data: formData);
      if (res.data['fileName'] != null) {
        fileNames.add(res.data['fileName'] as String);
      }
    }
    return fileNames;
  }

  Future<void> _submitReview() async {
    final c = context.sevaColors;
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a star rating'),
          backgroundColor: c.warning,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      final user = ref.read(authProvider).user;
      final dio = ref.read(dioClientProvider).dio;

      List<String> photoFileNames = [];
      if (_selectedPhotos.isNotEmpty) {
        setState(() => _isUploadingPhotos = true);
        photoFileNames = await _uploadPhotos();
        if (!mounted) return;
        setState(() => _isUploadingPhotos = false);
      }

      await dio.post(
        '/reviews',
        data: {
          'client': {'id': user?.id},
          'worker': {'id': widget.workerId},
          'jobPost': {'id': widget.jobId},
          'rating': _rating,
          'comment': _commentController.text.trim(),
          'photoUrls': photoFileNames.join(','),
          'tags': _selectedTags.join(','),
        },
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(LucideIcons.checkCircle2, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Review submitted',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: c.positive,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException && e.response?.data is Map
          ? (e.response!.data['message'] ?? 'Failed to submit review').toString()
          : 'Error: $e';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: c.danger),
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
    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Rate and review',
        showBack: true,
        onBack: () => context.pop(),
      ),
      body: _isCheckingReview
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: const [
                  SevaSkeleton(height: 88, radius: AppTheme.radiusCard),
                  SizedBox(height: 14),
                  SevaSkeleton(height: 150, radius: AppTheme.radiusCard),
                ],
              ),
            )
          : _hasAlreadyReviewed
              ? _buildAlreadyReviewedState(c)
              : _buildReviewForm(c),
    );
  }

  Widget _buildAlreadyReviewedState(SevaLinkColors c) {
    return SevaEmptyState(
      icon: LucideIcons.checkCircle2,
      title: 'Review already submitted',
      message:
          'You have already reviewed this job. Your feedback helps the community.',
      actionLabel: 'Go back',
      onAction: () => context.pop(),
    );
  }

  Widget _buildReviewForm(SevaLinkColors c) {
    final workerName = widget.workerName ?? 'the specialist';
    final commentLen = _commentController.text.length;
    final isOverLimit = commentLen > _maxChars;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SevaCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SevaAvatar(name: workerName, radius: 26, verified: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How was your experience with',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        workerName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Star Rating Section
          SevaCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text(
                  'Overall rating',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) {
                      final filled = i < _rating;
                      return GestureDetector(
                        onTap: () => _onStarTap(i),
                        child: Semantics(
                          button: true,
                          label: 'Rate ${i + 1} star${i == 0 ? '' : 's'}',
                          child: AnimatedBuilder(
                            animation: _starScales[i],
                            builder: (context, child) => Transform.scale(
                              scale: _starScales[i].value,
                              child: child,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: AnimatedSwitcher(
                                duration: SevaMotion.fast,
                                child: Icon(
                                  filled
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  key: ValueKey('$i-$filled'),
                                  color: filled ? c.warning : c.border,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: SevaMotion.fast,
                  child: Text(
                    _ratingLabel,
                    key: ValueKey(_rating),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _ratingColor(c),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 1-tap Compliment Pills
          SevaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What stood out?',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tap any compliments that apply',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _kComplimentTags.map((tag) {
                    final selected = _selectedTags.contains(tag);
                    return SevaTapScale(
                      onTap: () => _toggleTag(tag),
                      child: AnimatedContainer(
                        duration: SevaMotion.fast,
                        curve: SevaMotion.easeOut,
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (selected) ...[
                              Icon(
                                LucideIcons.check,
                                size: 14,
                                color: c.accent,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                tag,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected ? c.accent : c.textSecondary,
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Review textarea
          SevaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Write a review (optional)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _commentController,
                  maxLines: 4,
                  style: TextStyle(color: c.textPrimary, fontSize: 14),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText:
                        'Share details about punctuality, quality of work, and pricing clarity...',
                    hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
                    filled: true,
                    fillColor: c.cardBg2,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                      borderSide: BorderSide(color: c.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                      borderSide: BorderSide(color: c.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                      borderSide: BorderSide(color: c.accent, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '$commentLen / $_maxChars',
                      style: TextStyle(
                        fontSize: 12,
                        color: isOverLimit ? c.danger : c.textMuted,
                        fontWeight:
                            isOverLimit ? FontWeight.w600 : FontWeight.w400,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Photo section
          SevaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Add photos',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '(optional, up to 5)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (_selectedPhotos.length < 5)
                        SevaTapScale(
                          onTap: _pickPhotos,
                          child: Container(
                            width: 80,
                            height: 80,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusControl,
                              ),
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  LucideIcons.imagePlus,
                                  color: c.accent,
                                  size: 22,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Gallery',
                                  style: TextStyle(
                                    color: c.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ..._selectedPhotos.asMap().entries.map((entry) {
                        final index = entry.key;
                        final photo = entry.value;
                        return Container(
                          width: 80,
                          height: 80,
                          margin: const EdgeInsets.only(right: 10),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusControl,
                                ),
                                child: Image.file(
                                  photo,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removePhoto(index),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: c.danger,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      LucideIcons.x,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          SevaButton(
            label: _isUploadingPhotos
                ? 'Uploading photos...'
                : _rating == 0
                    ? 'Select a rating first'
                    : 'Submit review',
            icon: LucideIcons.send,
            loading: _isLoading,
            onPressed:
                (_isLoading || isOverLimit || _rating == 0) ? null : _submitReview,
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

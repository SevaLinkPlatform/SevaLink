import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../data/models/job.dart';
import '../core/constants/api_endpoints.dart';
import 'auth_provider.dart';


// ─── Worker Stats (from GET /api/workers/me/cockpit or /api/workers) ────────

class WorkerStats {
  final int totalJobs;
  final double rating;
  final int? workerId; // backend worker row ID (different from user ID)
  final String fullName;
  final String phoneNumber;
  final String location;
  final String bio;
  final List<String> skills;
  final String hourlyRate;
  final String? profileImageUrl;
  final int? categoryId;
  final String? categoryName;
  final double? latitude;
  final double? longitude;
  final int experienceYears;
  final bool isAvailable;
  final double todayEarnings;
  final double monthEarnings;
  final List<double> weeklyEarnings;
  final String status;
  final String? rejectionReason;
  final String rateType;
  final int? activeJobId;
  final String? activeJobTitle;
  final String? activeJobLocation;
  final String? activeJobStatus;
  final double? activeJobAgreedPrice;

  const WorkerStats({
    this.totalJobs = 0,
    this.rating = 0.0,
    this.workerId,
    this.fullName = '',
    this.phoneNumber = '',
    this.location = '',
    this.bio = '',
    this.skills = const [],
    this.hourlyRate = '',
    this.profileImageUrl,
    this.categoryId,
    this.categoryName,
    this.latitude,
    this.longitude,
    this.experienceYears = 0,
    this.isAvailable = true,
    this.todayEarnings = 0.0,
    this.monthEarnings = 0.0,
    this.weeklyEarnings = const [],
    this.status = 'PENDING',
    this.rejectionReason,
    this.rateType = 'PER_HOUR',
    this.activeJobId,
    this.activeJobTitle,
    this.activeJobLocation,
    this.activeJobStatus,
    this.activeJobAgreedPrice,
  });

  WorkerStats copyWith({
    int? totalJobs,
    double? rating,
    int? workerId,
    String? fullName,
    String? phoneNumber,
    String? location,
    String? bio,
    List<String>? skills,
    String? hourlyRate,
    String? profileImageUrl,
    int? categoryId,
    String? categoryName,
    double? latitude,
    double? longitude,
    int? experienceYears,
    bool? isAvailable,
    double? todayEarnings,
    double? monthEarnings,
    List<double>? weeklyEarnings,
    String? status,
    String? rejectionReason,
    String? rateType,
    int? activeJobId,
    String? activeJobTitle,
    String? activeJobLocation,
    String? activeJobStatus,
    double? activeJobAgreedPrice,
    bool clearProfileImageUrl = false,
    bool clearActiveJob = false,
  }) {
    return WorkerStats(
      totalJobs: totalJobs ?? this.totalJobs,
      rating: rating ?? this.rating,
      workerId: workerId ?? this.workerId,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      location: location ?? this.location,
      bio: bio ?? this.bio,
      skills: skills ?? this.skills,
      hourlyRate: hourlyRate ?? this.hourlyRate,
      profileImageUrl: clearProfileImageUrl ? null : (profileImageUrl ?? this.profileImageUrl),
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      experienceYears: experienceYears ?? this.experienceYears,
      isAvailable: isAvailable ?? this.isAvailable,
      todayEarnings: todayEarnings ?? this.todayEarnings,
      monthEarnings: monthEarnings ?? this.monthEarnings,
      weeklyEarnings: weeklyEarnings ?? this.weeklyEarnings,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rateType: rateType ?? this.rateType,
      activeJobId: clearActiveJob ? null : (activeJobId ?? this.activeJobId),
      activeJobTitle: clearActiveJob ? null : (activeJobTitle ?? this.activeJobTitle),
      activeJobLocation: clearActiveJob ? null : (activeJobLocation ?? this.activeJobLocation),
      activeJobStatus: clearActiveJob ? null : (activeJobStatus ?? this.activeJobStatus),
      activeJobAgreedPrice: clearActiveJob ? null : (activeJobAgreedPrice ?? this.activeJobAgreedPrice),
    );
  }
}

// ─── Feed State ───────────────────────────────────────────────────────────────

class WorkerFeedState {
  final List<Job> jobs;
  final bool isLoading;
  final String? error;
  final WorkerStats stats;

  const WorkerFeedState({
    this.jobs = const [],
    this.isLoading = false,
    this.error,
    this.stats = const WorkerStats(),
  });

  WorkerFeedState copyWith({
    List<Job>? jobs,
    bool? isLoading,
    String? error,
    WorkerStats? stats,
  }) {
    return WorkerFeedState(
      jobs: jobs ?? this.jobs,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      stats: stats ?? this.stats,
    );
  }
}

// ─── Notifier ─────────────────────────────────────────────────────────────────

class WorkerFeedNotifier extends Notifier<WorkerFeedState> {
  @override
  WorkerFeedState build() {
    // Watch authProvider so we rebuild/reload whenever auth state changes (login/logout)
    final authState = ref.watch(authProvider);

    if (authState.user == null) {
      return const WorkerFeedState();
    }

    // Automatically load feed when provider is first read or auth changes
    Future.microtask(() => loadFeed());
    return const WorkerFeedState(isLoading: true);
  }

  Future<void> loadFeed() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = ref.read(dioClientProvider).dio;

      // Fetch all open jobs for worker feed
      final jobsResponse = await dio.get('/jobs/feed');
      final List<dynamic> jobsData = jobsResponse.data;
      final jobs = jobsData.map((json) => Job.fromJson(json)).toList();

      // Try to fetch worker cockpit stats first, falling back to /workers
      WorkerStats stats = const WorkerStats();
      try {
        final user = ref.read(authProvider).user;
        if (user != null) {
          debugPrint('loadFeed: current user: id=${user.id}, name=${user.fullName}, role=${user.role}');
          stats = await _fetchWorkerStats(dio, user.id);
        }
      } catch (e, stack) {
        // Stats fetch failure is non-fatal — keep defaults
        debugPrint('Error fetching worker stats: $e');
        debugPrint(stack.toString());
      }

      state = state.copyWith(
        jobs: jobs,
        isLoading: false,
        stats: stats,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<WorkerStats> _fetchWorkerStats(Dio dio, int userId) async {
    try {
      final cockpitResponse = await dio.get('/workers/me/cockpit');
      if (cockpitResponse.statusCode == 200 &&
          cockpitResponse.data is Map<String, dynamic>) {
        final cockpit = cockpitResponse.data as Map<String, dynamic>;
        final rawStatus = cockpit['status'] as String?;
        final rawRejection = cockpit['rejectionReason'] as String?;
        final rawRateType = cockpit['rateType'] as String?;
        final rawProfileImage = cockpit['profileImageUrl'] as String?;
        final rawWeekly = cockpit['weeklyEarnings'];

        var stats = WorkerStats(
          workerId: (cockpit['workerId'] as num?)?.toInt(),
          fullName: cockpit['fullName'] as String? ?? '',
          profileImageUrl: (rawProfileImage != null && rawProfileImage.isNotEmpty)
              ? ApiEndpoints.rewriteImageUrl(rawProfileImage)
              : null,
          categoryId: (cockpit['categoryId'] as num?)?.toInt(),
          categoryName: cockpit['categoryName'] as String?,
          status: (rawStatus != null && rawStatus.trim().isNotEmpty)
              ? rawStatus.trim()
              : 'PENDING',
          rejectionReason: (rawRejection != null && rawRejection.trim().isNotEmpty)
              ? rawRejection.trim()
              : null,
          isAvailable: cockpit['isAvailable'] as bool? ?? true,
          hourlyRate: cockpit['hourlyRate']?.toString() ?? '',
          rateType: (rawRateType != null && rawRateType.trim().isNotEmpty)
              ? rawRateType.trim()
              : 'PER_HOUR',
          rating: (cockpit['rating'] as num?)?.toDouble() ?? 0.0,
          totalJobs: (cockpit['completedJobs'] as num?)?.toInt() ??
              (cockpit['totalJobs'] as num?)?.toInt() ??
              0,
          location: cockpit['location'] as String? ?? '',
          latitude: (cockpit['latitude'] as num?)?.toDouble(),
          longitude: (cockpit['longitude'] as num?)?.toDouble(),
          todayEarnings: (cockpit['todayEarnings'] as num?)?.toDouble() ?? 0.0,
          monthEarnings: (cockpit['monthEarnings'] as num?)?.toDouble() ?? 0.0,
          weeklyEarnings: rawWeekly is List
              ? rawWeekly.map((e) => (e as num?)?.toDouble() ?? 0.0).toList()
              : const [],
          activeJobId: (cockpit['activeJobId'] as num?)?.toInt(),
          activeJobTitle: cockpit['activeJobTitle'] as String?,
          activeJobLocation: cockpit['activeJobLocation'] as String?,
          activeJobStatus: cockpit['activeJobStatus'] as String?,
          activeJobAgreedPrice:
              (cockpit['activeJobAgreedPrice'] as num?)?.toDouble(),
        );

        // Hydrate editable profile fields (phone, bio, skills, experienceYears) if available
        if (stats.workerId != null) {
          try {
            final workerResponse = await dio.get('/workers/${stats.workerId}');
            if (workerResponse.statusCode == 200 &&
                workerResponse.data is Map<String, dynamic>) {
              final w = workerResponse.data as Map<String, dynamic>;
              final userEntry = w['user'] as Map<String, dynamic>? ?? {};
              final String skillsString = w['skills'] as String? ?? '';
              final parsedSkills = skillsString
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              stats = stats.copyWith(
                phoneNumber: userEntry['phoneNumber'] as String? ?? '',
                bio: w['bio'] as String? ?? '',
                skills: parsedSkills,
                experienceYears: (w['experienceYears'] as num?)?.toInt() ?? 0,
              );
            }
          } catch (_) {
            // Non-fatal: cockpit fields remain intact
          }
        }
        return stats;
      }
    } catch (e) {
      debugPrint('loadFeed: /workers/me/cockpit unavailable, falling back to /workers: $e');
    }

    // Fallback to /workers list matching current user id
    final workersResponse = await dio.get('/workers');
    final List<dynamic> workersData = workersResponse.data;
    debugPrint('loadFeed: fetched ${workersData.length} workers');

    final workerEntry = workersData.firstWhere(
      (w) {
        if (w == null || w is! Map) return false;
        final userMap = w['user'];
        if (userMap == null || userMap is! Map) return false;
        final wUserId = userMap['id'];
        return wUserId != null && wUserId.toString() == userId.toString();
      },
      orElse: () => null,
    );
    debugPrint('loadFeed: matched worker entry: $workerEntry');

    if (workerEntry == null) return const WorkerStats();

    final userEntry = workerEntry['user'] ?? {};
    final String skillsString = workerEntry['skills'] as String? ?? '';
    final List<String> parsedSkills = skillsString
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final rawStatus = workerEntry['status'] as String?;
    final rawRejection = workerEntry['rejectionReason'] as String?;
    final rawRateType = workerEntry['rateType'] as String?;

    return WorkerStats(
      totalJobs: workerEntry['totalJobs'] ?? 0,
      rating: (workerEntry['rating'] ?? 0.0).toDouble(),
      workerId: workerEntry['id'],
      fullName: userEntry['fullName'] ?? '',
      phoneNumber: userEntry['phoneNumber'] ?? '',
      location: userEntry['location'] ?? '',
      bio: workerEntry['bio'] ?? '',
      skills: parsedSkills,
      hourlyRate: workerEntry['hourlyRate']?.toString() ?? '',
      profileImageUrl: userEntry['profileImageUrl'] != null
          ? ApiEndpoints.rewriteImageUrl(userEntry['profileImageUrl'] as String)
          : null,
      categoryId: workerEntry['category']?['id'],
      categoryName: workerEntry['category']?['name'],
      latitude: workerEntry['latitude'] != null
          ? (workerEntry['latitude'] as num).toDouble()
          : null,
      longitude: workerEntry['longitude'] != null
          ? (workerEntry['longitude'] as num).toDouble()
          : null,
      experienceYears: workerEntry['experienceYears'] ?? 0,
      isAvailable: workerEntry['isAvailable'] ?? workerEntry['available'] ?? true,
      status: (rawStatus != null && rawStatus.trim().isNotEmpty)
          ? rawStatus.trim()
          : 'PENDING',
      rejectionReason: (rawRejection != null && rawRejection.trim().isNotEmpty)
          ? rawRejection.trim()
          : null,
      rateType: (rawRateType != null && rawRateType.trim().isNotEmpty)
          ? rawRateType.trim()
          : 'PER_HOUR',
    );
  }

  Future<void> updateWorkerProfile({
    required String fullName,
    required String phoneNumber,
    required String location,
    required String bio,
    required List<String> skills,
    required String hourlyRate,
    int? categoryId,
    double? latitude,
    double? longitude,
    int? experienceYears,
    String? rateType,
  }) async {
    final workerId = state.stats.workerId;
    if (workerId == null) throw Exception('Worker ID not found');

    final dio = ref.read(dioClientProvider).dio;
    final rateDouble = double.tryParse(hourlyRate.replaceAll(',', '')) ?? 0.0;

    final response = await dio.put(
      '/workers/$workerId/profile',
      data: {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'location': location,
        'bio': bio,
        'skills': skills.join(','),
        'hourlyRate': rateDouble,
        'categoryId': categoryId,
        'latitude': latitude,
        'longitude': longitude,
        'experienceYears': experienceYears,
        'rateType': ?rateType,
      },
    );

    if (response.statusCode == 200) {
      final updatedWorker = response.data;
      final userEntry = updatedWorker['user'] ?? {};
      final String skillsString = updatedWorker['skills'] as String? ?? '';
      final List<String> parsedSkills = skillsString
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final rawRateType = updatedWorker['rateType'] as String?;

      state = state.copyWith(
        stats: state.stats.copyWith(
          fullName: userEntry['fullName'] ?? '',
          phoneNumber: userEntry['phoneNumber'] ?? '',
          location: userEntry['location'] ?? '',
          bio: updatedWorker['bio'] ?? '',
          skills: parsedSkills,
          hourlyRate: updatedWorker['hourlyRate']?.toString() ?? '',
          profileImageUrl: userEntry['profileImageUrl'] != null
              ? ApiEndpoints.rewriteImageUrl(userEntry['profileImageUrl'] as String)
              : null,
          categoryId: updatedWorker['category']?['id'],
          categoryName: updatedWorker['category']?['name'],
          latitude: updatedWorker['latitude'] != null ? (updatedWorker['latitude'] as num).toDouble() : null,
          longitude: updatedWorker['longitude'] != null ? (updatedWorker['longitude'] as num).toDouble() : null,
          experienceYears: updatedWorker['experienceYears'] ?? 0,
          rateType: (rawRateType != null && rawRateType.trim().isNotEmpty)
              ? rawRateType.trim()
              : rateType,
        ),
      );
    } else {
      throw Exception('Failed to update worker profile');
    }
  }

  Future<void> uploadWorkerProfileImage(String filePath, String fileName, List<int> bytes) async {
    final workerId = state.stats.workerId;
    if (workerId == null) throw Exception('Worker ID not found');

    final dio = ref.read(dioClientProvider).dio;

    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    final response = await dio.post(
      '/workers/$workerId/profile/image',
      data: formData,
    );

    if (response.statusCode == 200) {
      final updatedWorker = response.data;
      final userEntry = updatedWorker['user'] ?? {};

      state = state.copyWith(
        stats: state.stats.copyWith(
          profileImageUrl: userEntry['profileImageUrl'] != null
              ? ApiEndpoints.rewriteImageUrl(userEntry['profileImageUrl'] as String)
              : null,
        ),
      );
    } else {
      throw Exception('Failed to upload profile image');
    }
  }

  Future<void> updateAvailability(bool available) async {
    final workerId = state.stats.workerId;
    if (workerId == null) return;

    final dio = ref.read(dioClientProvider).dio;
    final response = await dio.put(
      '/workers/$workerId/availability',
      queryParameters: {'status': available},
    );

    if (response.statusCode == 200) {
      state = state.copyWith(
        stats: state.stats.copyWith(isAvailable: available),
      );
    }
  }

  Future<void> updateLocation({
    required String location,
    double? latitude,
    double? longitude,
  }) async {
    final stats = state.stats;
    final workerId = stats.workerId;
    if (workerId != null && latitude != null && longitude != null) {
      final dio = ref.read(dioClientProvider).dio;
      final response = await dio.put(
        '/workers/$workerId/location',
        queryParameters: {
          'latitude': latitude,
          'longitude': longitude,
          if (location.trim().isNotEmpty) 'location': location.trim(),
        },
      );
      if (response.statusCode == 200) {
        state = state.copyWith(
          stats: stats.copyWith(
            location: location,
            latitude: latitude,
            longitude: longitude,
          ),
        );
        return;
      }
      throw Exception('Failed to update worker location');
    }

    await updateWorkerProfile(
      fullName: stats.fullName,
      phoneNumber: stats.phoneNumber,
      location: location,
      bio: stats.bio,
      skills: stats.skills,
      hourlyRate: stats.hourlyRate,
      categoryId: stats.categoryId,
      latitude: latitude,
      longitude: longitude,
    );
  }

  /// Pull-to-refresh
  Future<void> refresh() => loadFeed();
}

final workerFeedProvider =
    NotifierProvider<WorkerFeedNotifier, WorkerFeedState>(
  WorkerFeedNotifier.new,
);

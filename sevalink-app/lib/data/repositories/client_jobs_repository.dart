import 'package:dio/dio.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/network/dio_client.dart';
import '../../shared/widgets/seva_trade_catalog.dart';

class ClientJobsRepository {
  final DioClient _dioClient;

  ClientJobsRepository(this._dioClient);

  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final response = await _dioClient.dio.get('/categories');
      if (response.statusCode == 200 && response.data is List) {
        return List<Map<String, dynamic>>.from(
          (response.data as List).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
      }
    } catch (_) {}
    return [
      for (var i = 0; i < SevaTradeCatalog.all.length; i++)
        {
          'id': i + 1,
          'name': SevaTradeCatalog.all[i].label,
          'key': SevaTradeCatalog.all[i].key,
        },
    ];
  }

  Future<Map<String, dynamic>> getJobStats(int clientId) async {
    try {
      final response = await _dioClient.dio.get('/jobs/client/$clientId/stats');
      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      }
      throw Exception('Failed to fetch job stats');
    } catch (e) {
      throw Exception('Error fetching job stats: $e');
    }
  }

  List<String> _parsePhotos(dynamic rawPhotos) {
    if (rawPhotos is List) {
      return rawPhotos
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .map(ApiEndpoints.rewriteImageUrl)
          .toList();
    }
    if (rawPhotos is String && rawPhotos.trim().isNotEmpty) {
      return rawPhotos
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .map(ApiEndpoints.rewriteImageUrl)
          .toList();
    }
    return const [];
  }

  Map<String, dynamic> _enrichClientJobDto(Map<String, dynamic> raw) {
    final job = Map<String, dynamic>.from(raw);
    final rawAvatars = job['quoteWorkerAvatars'];
    final rewrittenAvatars = rawAvatars is List
        ? rawAvatars
            .map((a) {
              final s = a?.toString().trim() ?? '';
              return s.isNotEmpty ? ApiEndpoints.rewriteImageUrl(s) : '';
            })
            .toList()
        : <String>[];

    final assignedAvatarRaw = job['assignedWorkerAvatar']?.toString().trim() ?? '';
    final rewrittenAssignedAvatar = assignedAvatarRaw.isNotEmpty
        ? ApiEndpoints.rewriteImageUrl(assignedAvatarRaw)
        : null;

    job['quoteWorkerAvatars'] = rewrittenAvatars;
    job['assignedWorkerAvatar'] = rewrittenAssignedAvatar;
    job['photosList'] = _parsePhotos(job['photos']);
    job['urgency'] = (job['urgency'] is String && (job['urgency'] as String).trim().isNotEmpty)
        ? (job['urgency'] as String).trim()
        : 'FLEXIBLE';
    return job;
  }

  Future<List<Map<String, dynamic>>> getJobsWithQuotes(int clientId, {String? status}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status != 'ALL') {
        queryParams['status'] = status;
      }
      final response = await _dioClient.dio.get(
        '/jobs/client/$clientId/with-quotes',
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        final rawList = List<Map<String, dynamic>>.from(response.data);
        return rawList.map(_enrichClientJobDto).toList();
      }
      throw Exception('Failed to fetch jobs');
    } catch (e) {
      throw Exception('Error fetching jobs: $e');
    }
  }

  Future<String> uploadJobPhoto(
    String filePath,
    String fileName,
    List<int> bytes,
  ) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      });
      final response = await _dioClient.dio.post(
        '/jobs/upload-photo',
        data: formData,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        if (data is Map<String, dynamic>) {
          final uploaded = (data['url'] ?? data['fileName'] ?? '').toString();
          if (uploaded.isNotEmpty) {
            return uploaded;
          }
        }
        throw Exception('Invalid upload response');
      }
      throw Exception('Failed to upload job photo');
    } catch (e) {
      throw Exception('Error uploading job photo: $e');
    }
  }

  Future<Map<String, dynamic>> createJob(
    Map<String, dynamic> jobData, {
    int? invitedWorkerId,
    List<String>? photos,
  }) async {
    try {
      final payload = Map<String, dynamic>.from(jobData);
      if (invitedWorkerId != null) {
        payload['invitedWorkerId'] = invitedWorkerId;
      }
      if (photos != null && photos.isNotEmpty) {
        payload['photos'] = photos
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .join(',');
      } else if (payload['photos'] is List) {
        payload['photos'] = (payload['photos'] as List)
            .map((p) => p.toString().trim())
            .where((p) => p.isNotEmpty)
            .join(',');
      }

      final response = await _dioClient.dio.post(
        '/jobs',
        data: payload,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data as Map<String, dynamic>;
      }
      throw Exception('Failed to create job');
    } catch (e) {
      throw Exception('Error creating job: $e');
    }
  }

  Future<void> deleteJob(int jobId) async {
    try {
      final response = await _dioClient.dio.delete('/jobs/$jobId');
      if (response.statusCode == 200) {
        return;
      }
      throw Exception('Failed to delete job');
    } catch (e) {
      throw Exception('Error deleting job: $e');
    }
  }
}

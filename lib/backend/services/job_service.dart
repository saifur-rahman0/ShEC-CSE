import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/jobs/models/job_state.dart';
import '../../features/profile/models/profile_state.dart';
import '../../core/services/cache_service.dart';
import '../../core/services/database_helper.dart';
import '../../core/services/connectivity_service.dart';
import 'notification_service.dart';
import 'activity_service.dart';

class JobService {
  static final SupabaseClient _client = Supabase.instance.client;
  static List<JobItem> _jobItems = [];

  static final StreamController<List<JobItem>> _jobsStreamController = StreamController.broadcast();
  static Stream<List<JobItem>> get jobsStream => _jobsStreamController.stream;

  static List<JobItem> get jobItems => _jobItems;

  static Future<List<JobItem>> fetchJobs({bool forceRefresh = false}) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      final cachedJobsStr = await DatabaseHelper.instance.getCache('jobs');
      if (cachedJobsStr != null) {
        try {
          final List decoded = json.decode(cachedJobsStr);
          _jobItems = decoded.map((row) => JobItem.fromJson(row)).toList();
          _jobsStreamController.add(_jobItems);
          debugPrint('Successfully loaded jobs from local SQLite database.');
          return _jobItems;
        } catch (e) {
          debugPrint('Error deserializing cached jobs: $e');
        }
      }
      return _jobItems;
    }

    if (!forceRefresh && !CacheService.isStale(CacheKeys.jobsRecommended)) return _jobItems;
    
    final isAdmin = currentProfile.value.role != UserRole.student;
    
    var query = _client.from('jobs').select();
    if (!isAdmin) {
      query = query.eq('is_approved', true).eq('is_visible', true);
    }
    
    final response = await query.order('created_at', ascending: false);
    _jobItems = (response as List).map((row) => JobItem.fromJson(row)).toList();

    _jobsStreamController.add(_jobItems);
    CacheService.markFresh(CacheKeys.jobsRecommended);

    // Save to SQLite
    await DatabaseHelper.instance.saveCache('jobs', json.encode(response));

    return _jobItems;
  }

  static Future<void> addJobToDB(JobItem job) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      ConnectivityService.showNoInternetToast(message: 'Internet connection required to post jobs.');
      throw Exception('Network connection required');
    }
    final profile = currentProfile.value;
    final isSuperUser = profile.designation == 'President' || profile.designation == 'Vice President';
    
    final data = job.toJson();
    data['is_approved'] = isSuperUser;
    data['is_visible'] = true;
    data['created_by_name'] = profile.name;
    
    Map<String, dynamic> response;
    try {
      response = await _client
          .from('jobs')
          .insert(data)
          .select()
          .single();
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST204') {
        data.remove('is_referral');
        data.remove('referred_by');
        response = await _client
            .from('jobs')
            .insert(data)
            .select()
            .single();
      } else {
        rethrow;
      }
    }

    final newJob = JobItem.fromJson(response);
    _jobItems = List.from(_jobItems)..insert(0, newJob);
    _jobsStreamController.add(_jobItems);
    CacheService.invalidate(CacheKeys.jobsRecommended);
    ActivityService.log(
      action: 'posted',
      module: 'jobs',
      entityTitle: job.role,
      entityId: newJob.id,
      metadata: {'company': job.company},
    );
  }

  static Future<void> updateJobInDB(JobItem job) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      ConnectivityService.showNoInternetToast(message: 'Internet connection required to update jobs.');
      throw Exception('Network connection required');
    }
    final data = job.toJson();
    data.remove('is_approved'); // Don't overwrite existing status on normal edit
    
    try {
      await _client
          .from('jobs')
          .update(data)
          .eq('id', job.id);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST204') {
        data.remove('is_referral');
        data.remove('referred_by');
        await _client
            .from('jobs')
            .update(data)
            .eq('id', job.id);
      } else {
        rethrow;
      }
    }
        
    CacheService.invalidate(CacheKeys.jobsRecommended);
    await fetchJobs(forceRefresh: true);
    ActivityService.log(
      action: 'updated',
      module: 'jobs',
      entityTitle: job.role,
      entityId: job.id,
    );
  }

  static Future<void> approveJob(String id) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      ConnectivityService.showNoInternetToast(message: 'Internet connection required to approve jobs.');
      throw Exception('Network connection required');
    }
    await _client.from('jobs').update({'is_approved': true}).eq('id', id);
    CacheService.invalidate(CacheKeys.jobsRecommended);
    await fetchJobs(forceRefresh: true);
    ActivityService.log(
      action: 'approved',
      module: 'jobs',
      entityTitle: 'Job #$id',
      entityId: id,
    );
  }

  static Future<void> toggleJobVisibility(String id, bool isVisible) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      ConnectivityService.showNoInternetToast(message: 'Internet connection required to toggle job visibility.');
      throw Exception('Network connection required');
    }
    await _client.from('jobs').update({'is_visible': isVisible}).eq('id', id);
    CacheService.invalidate(CacheKeys.jobsRecommended);
    await fetchJobs(forceRefresh: true);
  }

  static Future<void> deleteJobFromDB(String id) async {
    final isOnline = await ConnectivityService.hasInternet();
    if (!isOnline) {
      ConnectivityService.showNoInternetToast(message: 'Internet connection required to delete jobs.');
      throw Exception('Network connection required');
    }
    await _client
        .from('jobs')
        .delete()
        .eq('id', id);

    _jobItems = List.from(_jobItems)..removeWhere((job) => job.id == id);
    _jobsStreamController.add(_jobItems);
    CacheService.invalidate(CacheKeys.jobsRecommended);
    ActivityService.log(
      action: 'deleted',
      module: 'jobs',
      entityTitle: 'Job #$id',
      entityId: id,
    );
  }

  static RealtimeChannel? _jobChannel;

  // Real-time subscription
  static void subscribeToJobs() {
    if (_jobChannel != null) {
      return;
    }

    _jobChannel = _client
      .channel('public:jobs')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'jobs',
        callback: (payload) {
          if (payload.eventType == PostgresChangeEvent.insert) {
            final data = payload.newRecord;
            if (data['created_by_name'] != currentProfile.value.name) {
              NotificationService.incrementUnread('jobs');
              NotificationService.showNotification(
                id: 2,
                title: 'New Job Opening: ${data['title'] ?? 'Role'}',
                body: '${data['company'] ?? 'Company'} is hiring! Check it out in the Job Board.',
                category: 'jobs',
                payload: jsonEncode({'table': 'jobs', 'id': data['id']}),
              );
            }
          }
          fetchJobs(forceRefresh: true);
        },
      );
    
    _jobChannel!.subscribe();
  }

  static Future<void> unsubscribeFromJobs() async {
    if (_jobChannel != null) {
      try {
        await _client.removeChannel(_jobChannel!);
      } catch (e) {
        // Silently ignore
      }
      _jobChannel = null;
    }
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/profile/models/profile_state.dart';
import '../../features/activity_log/models/activity_log_model.dart';

class ActivityService {
  static final SupabaseClient _client = Supabase.instance.client;

  /// Log an administrative action. Silently fails on error so it never
  /// breaks the normal user flow.
  static Future<void> log({
    required String action,
    required String module,
    required String entityTitle,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final profile = currentProfile.value;
      if (profile.id.isEmpty) return; // Not logged in
      await _client.from('activity_logs').insert({
        'user_id': profile.id,
        'user_name': profile.name,
        'user_designation': profile.designation,
        'action': action,
        'module': module,
        'entity_title': entityTitle,
        'entity_id': entityId,
        'metadata': metadata,
      });
    } catch (e) {
      debugPrint('ActivityService.log error: $e');
    }
  }

  /// Fetch logs, optionally filtered by module.
  static Future<List<ActivityLog>> fetchLogs({
    int limit = 150,
    String? module,
  }) async {
    try {
      var query = _client.from('activity_logs').select();

      if (module != null && module != 'all') {
        query = query.eq('module', module);
      }

      final response = await query
          .order('created_at', ascending: false)
          .limit(limit);
      return (response as List)
          .map((r) => ActivityLog.fromJson(r as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('ActivityService.fetchLogs error: $e');
      return [];
    }
  }

  /// Fetch a summary count per module for the given period.
  static Future<Map<String, int>> fetchModuleSummary({int days = 30}) async {
    try {
      final since = DateTime.now().subtract(Duration(days: days)).toUtc().toIso8601String();
      final response = await _client
          .from('activity_logs')
          .select('module')
          .gte('created_at', since);

      final counts = <String, int>{};
      for (final row in (response as List)) {
        final m = row['module'] as String? ?? 'unknown';
        counts[m] = (counts[m] ?? 0) + 1;
      }
      return counts;
    } catch (e) {
      debugPrint('ActivityService.fetchModuleSummary error: $e');
      return {};
    }
  }

  /// Compute user contribution score based on actions in activity_logs
  static Future<int> fetchUserContributionScore(String userId) async {
    try {
      final response = await _client
          .from('activity_logs')
          .select('action, module')
          .eq('user_id', userId);
      
      int score = 0;
      for (final log in (response as List)) {
        final action = log['action'] as String? ?? '';
        final module = log['module'] as String? ?? '';
        
        if (action == 'created' && module == 'notices') {
          score += 10;
        } else if (action == 'created' && module == 'gallery') {
          score += 5;
        } else if (action == 'created' && module == 'jobs') {
          score += 8;
        } else if (action == 'approved') {
          score += 3;
        } else if (action == 'deleted') {
          score += -5;
        }
      }
      return score;
    } catch (e) {
      debugPrint('ActivityService.fetchUserContributionScore error: $e');
      return 0;
    }
  }

  /// Fetch leaderboard of committee members sorted by score
  static Future<List<Map<String, dynamic>>> fetchLeaderboard() async {
    try {
      final response = await _client
          .from('activity_logs')
          .select('user_id, user_name, user_designation, action, module');
      
      final Map<String, Map<String, dynamic>> userScores = {};
      
      for (final log in (response as List)) {
        final userId = log['user_id'] as String?;
        if (userId == null || userId.isEmpty) continue;

        final userName = log['user_name'] as String? ?? 'Unknown';
        final userDesignation = log['user_designation'] as String? ?? 'Committee Member';
        final action = log['action'] as String? ?? '';
        final module = log['module'] as String? ?? '';
        
        int points = 0;
        if (action == 'created' && module == 'notices') {
          points = 10;
        } else if (action == 'created' && module == 'gallery') {
          points = 5;
        } else if (action == 'created' && module == 'jobs') {
          points = 8;
        } else if (action == 'approved') {
          points = 3;
        } else if (action == 'deleted') {
          points = -5;
        }
        
        if (!userScores.containsKey(userId)) {
          userScores[userId] = {
            'id': userId,
            'name': userName,
            'designation': userDesignation,
            'score': 0,
          };
        }
        userScores[userId]!['score'] = (userScores[userId]!['score'] as int) + points;
      }
      
      final list = userScores.values.toList();
      list.sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
      return list;
    } catch (e) {
      debugPrint('ActivityService.fetchLeaderboard error: $e');
      return [];
    }
  }
}

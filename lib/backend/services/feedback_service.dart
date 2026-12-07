import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/offline_sync_service.dart';
import '../../features/profile/models/profile_state.dart';

class FeedbackService {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Returns `true` if sent immediately, or `false` if queued offline for auto-sync.
  static Future<bool> submitFeedback({
    required int rating,
    required String comment,
  }) async {
    final user = _client.auth.currentUser;
    final profile = currentProfile.value;
    final payload = {
      'user_id': user?.id,
      'user_name': profile.name.isEmpty ? 'Anonymous' : profile.name,
      'rating': rating,
      'comment': comment,
    };

    final isOnline = await ConnectivityService.hasInternet(triggerSyncOnReconnect: false);
    if (!isOnline) {
      await OfflineSyncService.enqueue(OfflineSyncService.actionSubmitFeedback, payload);
      return false;
    }

    await _client.from('feedbacks').insert(payload);
    return true;
  }

  static Future<List<Map<String, dynamic>>> getFeedbacks() async {
    final response = await _client
        .from('feedbacks')
        .select('*')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  static Future<void> deleteFeedback(String id) async {
    await _client.from('feedbacks').delete().eq('id', id);
  }
}

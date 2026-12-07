import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'connectivity_service.dart';
import 'database_helper.dart';

class QueuedAction {
  final int id;
  final String actionType;
  final Map<String, dynamic> payload;
  final int createdAt;

  const QueuedAction({
    required this.id,
    required this.actionType,
    required this.payload,
    required this.createdAt,
  });

  factory QueuedAction.fromRow(Map<String, dynamic> row) {
    final decoded = json.decode(row['payload'] as String);
    return QueuedAction(
      id: row['id'] as int,
      actionType: row['action_type'] as String,
      payload: Map<String, dynamic>.from(decoded as Map),
      createdAt: row['created_at'] as int,
    );
  }
}

class OfflineSyncService {
  static bool _isFlushing = false;
  static SupabaseClient get _client => Supabase.instance.client;

  static const String actionToggleBookmark = 'toggle_bookmark';
  static const String actionSubmitFeedback = 'submit_feedback';

  /// Builds a normalized bookmark sync payload.
  static Map<String, dynamic> buildBookmarkPayload({
    required String table,
    required String idColumn,
    required String itemId,
    required String userId,
    required bool shouldBookmark,
  }) {
    return {
      'table': table,
      'id_column': idColumn,
      'item_id': itemId,
      'user_id': userId,
      'should_bookmark': shouldBookmark,
    };
  }

  /// Queues a mutation in SQLite for replay on reconnect.
  static Future<void> enqueue(String actionType, Map<String, dynamic> payload) async {
    if (kIsWeb) return;
    await DatabaseHelper.instance.enqueueAction(actionType, json.encode(payload));
  }

  /// Flushes all pending offline actions FIFO when online.
  static Future<int> flushQueue() async {
    if (kIsWeb || _isFlushing) return 0;

    final online = await ConnectivityService.hasInternet(triggerSyncOnReconnect: false);
    if (!online) return 0;

    _isFlushing = true;
    int syncedCount = 0;

    try {
      final rows = await DatabaseHelper.instance.getPendingActions();
      for (final row in rows) {
        final action = QueuedAction.fromRow(row);
        final ok = await _executeAction(action);
        if (ok) {
          await DatabaseHelper.instance.deletePendingAction(action.id);
          syncedCount++;
        } else {
          // Stop if network failed mid-flush so FIFO order is preserved
          break;
        }
      }
    } catch (e) {
      debugPrint('OfflineSyncService flushQueue error: $e');
    } finally {
      _isFlushing = false;
      await DatabaseHelper.instance.refreshPendingCount();
    }

    return syncedCount;
  }

  static Future<bool> _executeAction(QueuedAction action) async {
    try {
      switch (action.actionType) {
        case actionToggleBookmark:
          final table = action.payload['table'] as String;
          final idCol = action.payload['id_column'] as String;
          final itemId = action.payload['item_id'] as String;
          final userId = action.payload['user_id'] as String;
          final shouldBookmark = action.payload['should_bookmark'] as bool;

          if (shouldBookmark) {
            await _client.from(table).upsert({'user_id': userId, idCol: itemId});
          } else {
            await _client.from(table).delete().eq('user_id', userId).eq(idCol, itemId);
          }
          return true;

        case actionSubmitFeedback:
          await _client.from('feedbacks').insert({
            'user_id': action.payload['user_id'],
            'user_name': action.payload['user_name'],
            'rating': action.payload['rating'],
            'comment': action.payload['comment'],
          });
          return true;

        default:
          debugPrint('Unknown queued action type: ${action.actionType}');
          return true; // Drop unrecognized action so queue isn't permanently blocked
      }
    } catch (e) {
      debugPrint('Failed executing queued action ${action.actionType}: $e');
      return false;
    }
  }
}

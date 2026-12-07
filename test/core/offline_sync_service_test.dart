import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/core/services/offline_sync_service.dart';

void main() {
  group('OfflineSyncService', () {
    test('buildBookmarkPayload formats table, column, item, and user fields', () {
      final payload = OfflineSyncService.buildBookmarkPayload(
        table: 'notice_bookmarks',
        idColumn: 'notice_id',
        itemId: 'notice-42',
        userId: 'user-7',
        shouldBookmark: true,
      );

      expect(payload['table'], 'notice_bookmarks');
      expect(payload['id_column'], 'notice_id');
      expect(payload['item_id'], 'notice-42');
      expect(payload['user_id'], 'user-7');
      expect(payload['should_bookmark'], isTrue);
    });

    test('QueuedAction.fromRow parses JSON payload accurately', () {
      final row = {
        'id': 12,
        'action_type': OfflineSyncService.actionSubmitFeedback,
        'payload': json.encode({
          'user_id': 'u1',
          'user_name': 'Saifur',
          'rating': 5,
          'comment': 'Great app!',
        }),
        'created_at': 1700000000,
      };

      final action = QueuedAction.fromRow(row);
      expect(action.id, 12);
      expect(action.actionType, OfflineSyncService.actionSubmitFeedback);
      expect(action.payload['rating'], 5);
      expect(action.payload['comment'], 'Great app!');
      expect(action.createdAt, 1700000000);
    });
  });
}

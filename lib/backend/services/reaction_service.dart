import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReactionService {
  static final SupabaseClient _client = Supabase.instance.client;

  // noticeId -> Map of reaction_type -> count
  static final ValueNotifier<Map<String, Map<String, int>>> noticeReactions = ValueNotifier({});
  // noticeId -> User's selected reaction_type (if any)
  static final ValueNotifier<Map<String, String?>> userNoticeReactions = ValueNotifier({});

  /// Fetch all reactions for a set of notices
  static Future<void> fetchReactionsForNotices(List<String> noticeIds) async {
    if (noticeIds.isEmpty) return;
    try {
      final user = _client.auth.currentUser;
      final response = await _client
          .from('notice_reactions')
          .select('notice_id, reaction_type, user_id')
          .inFilter('notice_id', noticeIds);

      final newReactions = Map<String, Map<String, int>>.from(noticeReactions.value);
      final newUserReactions = Map<String, String?>.from(userNoticeReactions.value);

      // Initialize defaults
      for (var id in noticeIds) {
        newReactions[id] = {};
        newUserReactions[id] = null;
      }

      for (final row in response as List) {
        final noticeId = row['notice_id'] as String;
        final type = row['reaction_type'] as String;
        final userId = row['user_id'] as String;

        // Count reaction
        newReactions[noticeId] ??= {};
        newReactions[noticeId]![type] = (newReactions[noticeId]![type] ?? 0) + 1;

        // Check if it's the current user's reaction
        if (user != null && userId == user.id) {
          newUserReactions[noticeId] = type;
        }
      }

      noticeReactions.value = newReactions;
      userNoticeReactions.value = newUserReactions;
    } catch (e) {
      debugPrint('Error fetching notice reactions: $e');
    }
  }

  /// Toggle or update a reaction for a notice
  static Future<void> toggleReaction(String noticeId, String reactionType) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final currentReactions = Map<String, Map<String, int>>.from(noticeReactions.value);
    final currentUserReactions = Map<String, String?>.from(userNoticeReactions.value);

    currentReactions[noticeId] ??= {};
    final previousUserReaction = currentUserReactions[noticeId];

    try {
      if (previousUserReaction == reactionType) {
        // Remove reaction
        currentUserReactions[noticeId] = null;
        currentReactions[noticeId]![reactionType] = (currentReactions[noticeId]![reactionType] ?? 1) - 1;
        if (currentReactions[noticeId]![reactionType]! <= 0) {
          currentReactions[noticeId]!.remove(reactionType);
        }

        // Optimistic UI update
        noticeReactions.value = currentReactions;
        userNoticeReactions.value = currentUserReactions;

        await _client.from('notice_reactions').delete().eq('user_id', user.id).eq('notice_id', noticeId);
      } else {
        // Change or Add reaction
        if (previousUserReaction != null) {
          // Remove old reaction count
          currentReactions[noticeId]![previousUserReaction] = (currentReactions[noticeId]![previousUserReaction] ?? 1) - 1;
          if (currentReactions[noticeId]![previousUserReaction]! <= 0) {
            currentReactions[noticeId]!.remove(previousUserReaction);
          }
        }
        
        // Add new reaction count
        currentUserReactions[noticeId] = reactionType;
        currentReactions[noticeId]![reactionType] = (currentReactions[noticeId]![reactionType] ?? 0) + 1;

        // Optimistic UI update
        noticeReactions.value = currentReactions;
        userNoticeReactions.value = currentUserReactions;

        // UPSERT reaction
        await _client.from('notice_reactions').upsert({
          'user_id': user.id,
          'notice_id': noticeId,
          'reaction_type': reactionType,
        }, onConflict: 'user_id, notice_id');
      }
    } catch (e) {
      debugPrint('Error toggling reaction: $e');
      // Ideally rollback state here if failed, but ignoring for simplicity
    }
  }
}

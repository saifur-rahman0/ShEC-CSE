import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BookmarkService {
  static final SupabaseClient _client = Supabase.instance.client;

  static final ValueNotifier<Set<String>> bookmarkedNoticeIds = ValueNotifier({});
  static final ValueNotifier<Set<String>> bookmarkedJobIds = ValueNotifier({});
  static final ValueNotifier<Set<String>> bookmarkedResourceIds = ValueNotifier({});

  // --- Notices ---
  static Future<void> toggleNoticeBookmark(String noticeId, bool isBookmarked) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      if (isBookmarked) {
        await _client.from('notice_bookmarks').delete().eq('user_id', user.id).eq('notice_id', noticeId);
        bookmarkedNoticeIds.value = Set.from(bookmarkedNoticeIds.value)..remove(noticeId);
      } else {
        await _client.from('notice_bookmarks').insert({
          'user_id': user.id,
          'notice_id': noticeId,
        });
        bookmarkedNoticeIds.value = Set.from(bookmarkedNoticeIds.value)..add(noticeId);
      }
    } catch (e) {
      debugPrint('Error toggling notice bookmark: $e');
    }
  }

  static Future<List<String>> getBookmarkedNoticeIds() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    try {
      final response = await _client.from('notice_bookmarks').select('notice_id').eq('user_id', user.id);
      final ids = (response as List).map((e) => e['notice_id'] as String).toSet();
      bookmarkedNoticeIds.value = ids;
      return ids.toList();
    } catch (e) {
      debugPrint('Error getting bookmarked notices: $e');
      return [];
    }
  }

  // --- Jobs ---
  static Future<void> toggleJobBookmark(String jobId, bool isBookmarked) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      if (isBookmarked) {
        await _client.from('job_bookmarks').delete().eq('user_id', user.id).eq('job_id', jobId);
        bookmarkedJobIds.value = Set.from(bookmarkedJobIds.value)..remove(jobId);
      } else {
        await _client.from('job_bookmarks').insert({
          'user_id': user.id,
          'job_id': jobId,
        });
        bookmarkedJobIds.value = Set.from(bookmarkedJobIds.value)..add(jobId);
      }
    } catch (e) {
      debugPrint('Error toggling job bookmark: $e');
    }
  }

  static Future<List<String>> getBookmarkedJobIds() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    try {
      final response = await _client.from('job_bookmarks').select('job_id').eq('user_id', user.id);
      final ids = (response as List).map((e) => e['job_id'] as String).toSet();
      bookmarkedJobIds.value = ids;
      return ids.toList();
    } catch (e) {
      debugPrint('Error getting bookmarked jobs: $e');
      return [];
    }
  }

  // --- Resources ---
  static Future<void> toggleResourceBookmark(String resourceId, bool isBookmarked) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      if (isBookmarked) {
        await _client.from('resource_bookmarks').delete().eq('user_id', user.id).eq('resource_id', resourceId);
        bookmarkedResourceIds.value = Set.from(bookmarkedResourceIds.value)..remove(resourceId);
      } else {
        await _client.from('resource_bookmarks').insert({
          'user_id': user.id,
          'resource_id': resourceId,
        });
        bookmarkedResourceIds.value = Set.from(bookmarkedResourceIds.value)..add(resourceId);
      }
    } catch (e) {
      debugPrint('Error toggling resource bookmark: $e');
    }
  }

  static Future<List<String>> getBookmarkedResourceIds() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    try {
      final response = await _client.from('resource_bookmarks').select('resource_id').eq('user_id', user.id);
      final ids = (response as List).map((e) => e['resource_id'] as String).toSet();
      bookmarkedResourceIds.value = ids;
      return ids.toList();
    } catch (e) {
      debugPrint('Error getting bookmarked resources: $e');
      return [];
    }
  }

  // --- Initialize All ---
  static Future<void> loadAllBookmarks() async {
    await Future.wait([
      getBookmarkedNoticeIds(),
      getBookmarkedJobIds(),
      getBookmarkedResourceIds(),
    ]);
  }
}

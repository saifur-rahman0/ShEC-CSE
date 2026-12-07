import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/database_helper.dart';
import '../../core/services/offline_sync_service.dart';

class BookmarkService {
  static SupabaseClient get _client => Supabase.instance.client;

  static final ValueNotifier<Set<String>> bookmarkedNoticeIds = ValueNotifier({});
  static final ValueNotifier<Set<String>> bookmarkedJobIds = ValueNotifier({});
  static final ValueNotifier<Set<String>> bookmarkedResourceIds = ValueNotifier({});

  static Future<void> _toggleBookmark({
    required String table,
    required String idColumn,
    required String cacheKey,
    required String itemId,
    required bool isBookmarked,
    required ValueNotifier<Set<String>> notifier,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final updated = Set<String>.from(notifier.value);
    if (isBookmarked) {
      updated.remove(itemId);
    } else {
      updated.add(itemId);
    }
    // Optimistically update reactive state and local SQLite cache immediately
    notifier.value = updated;
    await DatabaseHelper.instance.saveCache(cacheKey, json.encode(updated.toList()));

    final isOnline = await ConnectivityService.hasInternet(triggerSyncOnReconnect: false);
    if (!isOnline) {
      await OfflineSyncService.enqueue(
        OfflineSyncService.actionToggleBookmark,
        OfflineSyncService.buildBookmarkPayload(
          table: table,
          idColumn: idColumn,
          itemId: itemId,
          userId: user.id,
          shouldBookmark: !isBookmarked,
        ),
      );
      return;
    }

    try {
      if (isBookmarked) {
        await _client.from(table).delete().eq('user_id', user.id).eq(idColumn, itemId);
      } else {
        await _client.from(table).insert({
          'user_id': user.id,
          idColumn: itemId,
        });
      }
    } catch (e) {
      debugPrint('Error toggling bookmark ($table), queueing for sync: $e');
      await OfflineSyncService.enqueue(
        OfflineSyncService.actionToggleBookmark,
        OfflineSyncService.buildBookmarkPayload(
          table: table,
          idColumn: idColumn,
          itemId: itemId,
          userId: user.id,
          shouldBookmark: !isBookmarked,
        ),
      );
    }
  }

  static Future<List<String>> _fetchBookmarks({
    required String table,
    required String idColumn,
    required String cacheKey,
    required ValueNotifier<Set<String>> notifier,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return [];

    final isOnline = await ConnectivityService.hasInternet(triggerSyncOnReconnect: false);
    if (!isOnline) {
      final cachedStr = await DatabaseHelper.instance.getCache(cacheKey);
      if (cachedStr != null) {
        try {
          final ids = List<String>.from(json.decode(cachedStr) as List).toSet();
          notifier.value = ids;
          return ids.toList();
        } catch (_) {}
      }
      return notifier.value.toList();
    }

    try {
      final response = await _client.from(table).select(idColumn).eq('user_id', user.id);
      final ids = (response as List).map((e) => e[idColumn] as String).toSet();
      notifier.value = ids;
      await DatabaseHelper.instance.saveCache(cacheKey, json.encode(ids.toList()));
      return ids.toList();
    } catch (e) {
      debugPrint('Error getting bookmarks ($table): $e');
      return [];
    }
  }

  // --- Notices ---
  static Future<void> toggleNoticeBookmark(String noticeId, bool isBookmarked) =>
      _toggleBookmark(
        table: 'notice_bookmarks',
        idColumn: 'notice_id',
        cacheKey: 'bookmarks_notices',
        itemId: noticeId,
        isBookmarked: isBookmarked,
        notifier: bookmarkedNoticeIds,
      );

  static Future<List<String>> getBookmarkedNoticeIds() =>
      _fetchBookmarks(
        table: 'notice_bookmarks',
        idColumn: 'notice_id',
        cacheKey: 'bookmarks_notices',
        notifier: bookmarkedNoticeIds,
      );

  // --- Jobs ---
  static Future<void> toggleJobBookmark(String jobId, bool isBookmarked) =>
      _toggleBookmark(
        table: 'job_bookmarks',
        idColumn: 'job_id',
        cacheKey: 'bookmarks_jobs',
        itemId: jobId,
        isBookmarked: isBookmarked,
        notifier: bookmarkedJobIds,
      );

  static Future<List<String>> getBookmarkedJobIds() =>
      _fetchBookmarks(
        table: 'job_bookmarks',
        idColumn: 'job_id',
        cacheKey: 'bookmarks_jobs',
        notifier: bookmarkedJobIds,
      );

  // --- Resources ---
  static Future<void> toggleResourceBookmark(String resourceId, bool isBookmarked) =>
      _toggleBookmark(
        table: 'resource_bookmarks',
        idColumn: 'resource_id',
        cacheKey: 'bookmarks_resources',
        itemId: resourceId,
        isBookmarked: isBookmarked,
        notifier: bookmarkedResourceIds,
      );

  static Future<List<String>> getBookmarkedResourceIds() =>
      _fetchBookmarks(
        table: 'resource_bookmarks',
        idColumn: 'resource_id',
        cacheKey: 'bookmarks_resources',
        notifier: bookmarkedResourceIds,
      );

  // --- Initialize All ---
  static Future<void> loadAllBookmarks() async {
    await Future.wait([
      getBookmarkedNoticeIds(),
      getBookmarkedJobIds(),
      getBookmarkedResourceIds(),
    ]);
  }
}

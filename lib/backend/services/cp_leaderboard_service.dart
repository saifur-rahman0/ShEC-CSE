import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/database_helper.dart';

class CpCoderEntry {
  final String userId;
  final String name;
  final String batch;
  final String codeforcesHandle;
  final String vjudgeHandle;
  final int rating;
  final int maxRating;
  final String rank;
  final String? avatarUrl;

  const CpCoderEntry({
    required this.userId,
    required this.name,
    required this.batch,
    required this.codeforcesHandle,
    this.vjudgeHandle = '',
    this.rating = 0,
    this.maxRating = 0,
    this.rank = 'unrated',
    this.avatarUrl,
  });

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'name': name,
        'batch': batch,
        'codeforces_handle': codeforcesHandle,
        'vjudge_handle': vjudgeHandle,
        'rating': rating,
        'max_rating': maxRating,
        'rank': rank,
        'avatar_url': avatarUrl,
      };

  factory CpCoderEntry.fromJson(Map<String, dynamic> json) => CpCoderEntry(
        userId: json['user_id'] ?? '',
        name: json['name'] ?? 'Member',
        batch: json['batch'] ?? '',
        codeforcesHandle: json['codeforces_handle'] ?? '',
        vjudgeHandle: json['vjudge_handle'] ?? '',
        rating: json['rating'] as int? ?? 0,
        maxRating: json['max_rating'] as int? ?? 0,
        rank: json['rank'] ?? 'unrated',
        avatarUrl: json['avatar_url'],
      );
}

class CpLeaderboardService {
  static const String _cacheKey = 'cp_leaderboard_cache';
  static SupabaseClient get _client => Supabase.instance.client;

  /// Pure parser for Codeforces `user.info` JSON body, keyed by lowercase handle.
  static Map<String, Map<String, dynamic>> parseCodeforcesResponse(String body) {
    final decoded = json.decode(body);
    if (decoded is! Map<String, dynamic> || decoded['status'] != 'OK') {
      return {};
    }
    final result = decoded['result'];
    if (result is! List) return {};

    final Map<String, Map<String, dynamic>> map = {};
    for (final item in result) {
      if (item is Map<String, dynamic>) {
        final handle = (item['handle'] ?? '').toString().toLowerCase();
        if (handle.isNotEmpty) {
          map[handle] = item;
        }
      }
    }
    return map;
  }

  /// Combines Supabase member profiles with Codeforces rating data, sorted descending.
  static List<CpCoderEntry> mergeAndSortLeaderboard(
    List<Map<String, dynamic>> profiles,
    Map<String, Map<String, dynamic>> cfUsersByHandle,
  ) {
    final List<CpCoderEntry> entries = [];
    for (final p in profiles) {
      final cfHandle = (p['codeforces_handle'] ?? '').toString().trim();
      final vjHandle = (p['vjudge_handle'] ?? '').toString().trim();
      if (cfHandle.isEmpty && vjHandle.isEmpty) continue;

      final firstName = (p['first_name'] ?? '').toString().trim();
      final lastName = (p['last_name'] ?? '').toString().trim();
      final fullName = '$firstName $lastName'.trim();
      final cf = cfHandle.isNotEmpty ? cfUsersByHandle[cfHandle.toLowerCase()] : null;

      entries.add(CpCoderEntry(
        userId: (p['id'] ?? '').toString(),
        name: fullName.isEmpty ? 'CPC Member' : fullName,
        batch: (p['batch'] ?? '').toString(),
        codeforcesHandle: cfHandle,
        vjudgeHandle: vjHandle,
        rating: (cf?['rating'] as num?)?.toInt() ?? 0,
        maxRating: (cf?['maxRating'] as num?)?.toInt() ?? 0,
        rank: (cf?['rank'] ?? 'unrated').toString(),
        avatarUrl: cf?['titlePhoto']?.toString() ?? p['profile_pic']?.toString(),
      ));
    }

    entries.sort((a, b) {
      final cmp = b.rating.compareTo(a.rating);
      if (cmp != 0) return cmp;
      return b.maxRating.compareTo(a.maxRating);
    });
    return entries;
  }

  static Future<List<CpCoderEntry>> fetchLeaderboard({bool forceRefresh = false}) async {
    final online = await ConnectivityService.hasInternet(triggerSyncOnReconnect: false);
    if (!online) {
      return _loadCachedLeaderboard();
    }

    try {
      final profilesRaw = await _client
          .from('profiles')
          .select('id, first_name, last_name, batch, profile_pic, codeforces_handle, vjudge_handle')
          .eq('is_approved', true);

      final profiles = List<Map<String, dynamic>>.from(profilesRaw as List);
      final handles = profiles
          .map((p) => (p['codeforces_handle'] ?? '').toString().trim())
          .where((h) => h.isNotEmpty)
          .toSet()
          .toList();

      Map<String, Map<String, dynamic>> cfMap = {};
      if (handles.isNotEmpty) {
        try {
          final uri = Uri.parse(
            'https://codeforces.com/api/user.info?handles=${Uri.encodeComponent(handles.join(';'))}',
          );
          final res = await http.get(uri).timeout(const Duration(seconds: 8));
          if (res.statusCode == 200) {
            cfMap = parseCodeforcesResponse(res.body);
          }
        } catch (e) {
          debugPrint('Codeforces API fetch failed (using handle list): $e');
        }
      }

      final entries = mergeAndSortLeaderboard(profiles, cfMap);
      await DatabaseHelper.instance.saveCache(
        _cacheKey,
        json.encode(entries.map((e) => e.toJson()).toList()),
      );
      return entries;
    } on PostgrestException catch (e) {
      // Gracefully return empty if handle columns haven't been migrated yet
      if (e.code == '42703' || e.code == 'PGRST204') {
        return [];
      }
      return _loadCachedLeaderboard();
    } catch (e) {
      debugPrint('Error fetching CP leaderboard: $e');
      return _loadCachedLeaderboard();
    }
  }

  static Future<List<CpCoderEntry>> _loadCachedLeaderboard() async {
    final cached = await DatabaseHelper.instance.getCache(_cacheKey);
    if (cached == null) return [];
    try {
      final decoded = json.decode(cached) as List;
      return decoded
          .map((e) => CpCoderEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }
}

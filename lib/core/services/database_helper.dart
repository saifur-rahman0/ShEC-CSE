import 'dart:async';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  DatabaseHelper._internal();

  static Database? _database;

  /// Reactive count of queued offline mutations awaiting sync.
  final ValueNotifier<int> pendingSyncCount = ValueNotifier<int>(0);

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final pathString = join(dbPath, 'shec_cache.db');

    return await openDatabase(
      pathString,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE offline_cache (
        key TEXT PRIMARY KEY,
        data TEXT,
        updated_at INTEGER
      )
    ''');
    await _createPendingActionsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createPendingActionsTable(db);
    }
  }

  Future<void> _createPendingActionsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_actions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        action_type TEXT NOT NULL,
        payload TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  /// Inserts or replaces a cached JSON string for a given key.
  Future<void> saveCache(String key, String jsonData) async {
    try {
      final db = await database;
      await db.insert(
        'offline_cache',
        {
          'key': key,
          'data': jsonData,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('SQLite saveCache error ($key): $e');
    }
  }

  /// Retrieves the cached JSON string for a given key. Returns null if not cached.
  Future<String?> getCache(String key) async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'offline_cache',
        columns: ['data'],
        where: 'key = ?',
        whereArgs: [key],
      );

      if (maps.isNotEmpty) {
        return maps.first['data'] as String?;
      }
    } catch (e) {
      debugPrint('SQLite getCache error ($key): $e');
    }
    return null;
  }

  /// Deletes a specific key cache from the database.
  Future<void> clearCache(String key) async {
    try {
      final db = await database;
      await db.delete(
        'offline_cache',
        where: 'key = ?',
        whereArgs: [key],
      );
    } catch (e) {
      debugPrint('SQLite clearCache error ($key): $e');
    }
  }

  /// Deletes all cached records from the database.
  Future<void> clearAll() async {
    try {
      final db = await database;
      await db.delete('offline_cache');
    } catch (e) {
      debugPrint('SQLite clearAll error: $e');
    }
  }

  /// Enqueues an offline mutation to be replayed once connectivity returns.
  Future<int?> enqueueAction(String actionType, String jsonPayload) async {
    try {
      final db = await database;
      final id = await db.insert('pending_actions', {
        'action_type': actionType,
        'payload': jsonPayload,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      await refreshPendingCount();
      return id;
    } catch (e) {
      debugPrint('SQLite enqueueAction error ($actionType): $e');
      return null;
    }
  }

  /// Returns all queued offline actions ordered FIFO.
  Future<List<Map<String, dynamic>>> getPendingActions() async {
    try {
      final db = await database;
      return await db.query('pending_actions', orderBy: 'id ASC');
    } catch (e) {
      debugPrint('SQLite getPendingActions error: $e');
      return [];
    }
  }

  /// Removes a synced offline action by row ID.
  Future<void> deletePendingAction(int id) async {
    try {
      final db = await database;
      await db.delete('pending_actions', where: 'id = ?', whereArgs: [id]);
      await refreshPendingCount();
    } catch (e) {
      debugPrint('SQLite deletePendingAction error ($id): $e');
    }
  }

  /// Updates [pendingSyncCount] from SQLite.
  Future<void> refreshPendingCount() async {
    try {
      final db = await database;
      final result = await db.rawQuery('SELECT COUNT(*) AS cnt FROM pending_actions');
      final count = Sqflite.firstIntValue(result) ?? 0;
      pendingSyncCount.value = count;
    } catch (e) {
      debugPrint('SQLite refreshPendingCount error: $e');
    }
  }
}

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../domain/models/camera.dart';

class LocalDatabase {
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'mapa_camaras_ar.db');

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cameras (
            id TEXT PRIMARY KEY,
            legacy_id TEXT,
            legacy_dup_id TEXT,
            type TEXT NOT NULL,
            status TEXT NOT NULL,
            moderation_status TEXT NOT NULL,
            lat REAL NOT NULL,
            lng REAL NOT NULL,
            province TEXT NOT NULL,
            department TEXT,
            locality TEXT NOT NULL,
            neighborhood TEXT,
            address TEXT NOT NULL,
            route TEXT,
            kilometer REAL,
            max_speed_kmh INTEGER,
            direction TEXT NOT NULL,
            direction_detail TEXT,
            heading_deg INTEGER,
            source TEXT NOT NULL,
            equipment_series TEXT NOT NULL,
            traffic_light_code TEXT,
            notes TEXT,
            confirmations_count INTEGER NOT NULL DEFAULT 0,
            submitted_by TEXT,
            reviewed_by TEXT,
            reviewed_at TEXT,
            rejection_reason TEXT,
            verified_at TEXT,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            is_synced INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_local_cameras_province_locality ON cameras (province, locality)',
        );
        await db.execute(
          'CREATE INDEX idx_local_cameras_mod_status ON cameras (moderation_status)',
        );

        await db.execute('''
          CREATE TABLE pending_submissions (
            id TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE sync_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<int> countCameras() async {
    final db = await database;
    final res = await db.rawQuery('SELECT COUNT(*) AS cnt FROM cameras');
    return (res.first['cnt'] as int?) ?? 0;
  }

  Future<void> upsertCameras(List<Camera> cameras) async {
    if (cameras.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final cam in cameras) {
      batch.insert(
        'cameras',
        cam.toSqliteMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteCamerasByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.delete('cameras', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  Future<List<Camera>> getApprovedCameras() async {
    final db = await database;
    final rows = await db.query(
      'cameras',
      where: 'moderation_status = ? AND deleted_at IS NULL',
      whereArgs: [ModerationStatus.approved.dbValue],
      orderBy: 'province ASC, locality ASC, address ASC',
    );
    return rows.map(Camera.fromSqliteMap).toList(growable: false);
  }

  Future<List<Camera>> getPendingCameras() async {
    final db = await database;
    final rows = await db.query(
      'cameras',
      where: 'moderation_status = ? AND deleted_at IS NULL',
      whereArgs: [ModerationStatus.pending.dbValue],
      orderBy: 'created_at DESC',
    );
    return rows.map(Camera.fromSqliteMap).toList(growable: false);
  }

  Future<void> enqueuePendingSubmission(String id, String payloadJson) async {
    final db = await database;
    await db.insert(
      'pending_submissions',
      {
        'id': id,
        'payload_json': payloadJson,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, Object?>>> getPendingSubmissions() async {
    final db = await database;
    return db.query('pending_submissions', orderBy: 'created_at ASC');
  }

  Future<int> countPendingSubmissions() async {
    final db = await database;
    final res =
        await db.rawQuery('SELECT COUNT(*) AS cnt FROM pending_submissions');
    return (res.first['cnt'] as int?) ?? 0;
  }

  Future<void> removePendingSubmission(String id) async {
    final db = await database;
    await db.delete('pending_submissions', where: 'id = ?', whereArgs: [id]);
  }

  Future<String?> getSyncMeta(String key) async {
    final db = await database;
    final rows = await db.query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSyncMeta(String key, String value) async {
    final db = await database;
    await db.insert(
      'sync_meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

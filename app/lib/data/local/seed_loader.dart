import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/models/camera.dart';
import 'local_database.dart';

class SeedLoader {
  SeedLoader(this._localDb);

  static const String seedAssetPath = 'assets/seed/cameras_seed.json';

  final LocalDatabase _localDb;

  Future<void> ensureSeeded() async {
    final count = await _localDb.countCameras();
    if (count > 0) return;

    final rawJson = await rootBundle.loadString(seedAssetPath);
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final list = decoded['cameras'] as List<dynamic>? ?? const [];

    final cameras = list
        .whereType<Map<String, dynamic>>()
        .map((item) => Camera.fromJson(item, isSynced: true))
        .toList(growable: false);

    await _localDb.upsertCameras(cameras);
  }
}
